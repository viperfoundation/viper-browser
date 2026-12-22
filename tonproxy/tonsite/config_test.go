package tonsite

import (
	"context"
	"errors"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"sync/atomic"
	"testing"
	"time"
)

func TestBuiltinConfigUsable(t *testing.T) {
	c, err := builtinConfig()
	if err != nil {
		t.Fatal(err)
	}
	if len(c.Liteservers) == 0 || len(c.DHT.StaticNodes.Nodes) == 0 {
		t.Fatalf("built-in config has %d lite servers and %d DHT nodes", len(c.Liteservers), len(c.DHT.StaticNodes.Nodes))
	}
}

// Dead lite servers must surface as errNoLiteserver: that, and only that, lets RunProxy ask GitHub for a fresh config.
func TestDeadLiteserversDetected(t *testing.T) {
	c, _ := builtinConfig()
	c.Liteservers = c.Liteservers[:1]
	c.Liteservers[0].IP, c.Liteservers[0].Port = 0x7f000001, 1 // 127.0.0.1:1, refused at once
	if _, _, err := initDNSResolver(c); !errors.Is(err, errNoLiteserver) {
		t.Fatalf("got %v, want errNoLiteserver", err)
	}
}

// Live: VB_LIVE=1 go test -run LiveNoGitHub -v. A normal start reaches "ready" without fetching the config from GitHub.
func TestLiveNoGitHubAtStart(t *testing.T) {
	if os.Getenv("VB_LIVE") == "" {
		t.Skip("VB_LIVE not set")
	}
	var hits atomic.Int32
	gh := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { hits.Add(1); http.NotFound(w, r) }))
	defer gh.Close()
	old := globalConfigURL
	globalConfigURL = gh.URL
	defer func() { globalConfigURL = old }()

	l, _ := net.Listen("tcp", "127.0.0.1:0")
	addr := l.Addr().String()
	l.Close()
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	ch := make(chan State, 32)
	go RunProxy(ctx, addr, nil, ch, "", true, "", nil)
	t0 := time.Now()
	for s := range ch {
		if s.Stopped {
			t.Fatalf("proxy stopped: %s", s.State)
		}
		if s.Type == "ready" {
			break
		}
		if time.Since(t0) > 90*time.Second {
			t.Fatal("not ready in 90 s")
		}
	}
	t.Logf("ready in %v, config requests to GitHub: %d", time.Since(t0), hits.Load())
	if hits.Load() != 0 {
		t.Fatal("the network config was downloaded at start")
	}
}
