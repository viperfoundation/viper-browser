package tonsite

import (
	"context"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/json"
	"fmt"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"os"
	"os/exec"
	"runtime"
	"strings"
	"testing"
	"time"

	vpclient "github.com/viperfoundation/viper-proxy/client"
	"github.com/viperfoundation/viper-proxy/hop"
	"github.com/viperfoundation/viper-proxy/wire"
)

const noLeakProxy = "127.0.0.1:18797"

// With Viper Proxy on, the whole TON proxy (DNS, DHT, RLDP) must open no socket except the link to the ingress.
// The kernel checks it: the proxy runs in a child process under a macOS sandbox that kills it (SIGKILL) on any
// outbound IP packet or connection that is not to the ingress or to its own listener. The control child runs
// the same proxy without the tunnel and must die.
func TestTunnelOpensNoDirectSocket(t *testing.T) {
	if mode := os.Getenv("VB_NOLEAK"); mode != "" {
		noLeakChild(t, mode)
		return
	}
	if runtime.GOOS != "darwin" {
		t.Skip("needs macOS sandbox-exec")
	}
	if _, err := exec.LookPath("sandbox-exec"); err != nil {
		t.Skip(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	ek, _ := ecdh.X25519().GenerateKey(rand.Reader)
	eg := &hop.Egress{Key: ek, Resolve: func(context.Context, string) ([]byte, error) { return nil, hop.ErrNoRecord }}
	ea, err := eg.Listen("127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	go eg.Serve(ctx)
	ik, _ := ecdh.X25519().GenerateKey(rand.Reader)
	in := &hop.Ingress{Key: ik, Egress: map[netip.AddrPort]bool{ea.(*net.UDPAddr).AddrPort(): true}}
	ia, err := in.Listen("127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	go in.Serve(ctx)
	cfg, _ := json.Marshal(vpclient.Config{Ingress: ia.String(), IngressKey: wire.PublicHex(ik), Egress: ea.String(), EgressKey: wire.PublicHex(ek)})
	_, ingPort, _ := net.SplitHostPort(ia.String())
	_, proxyPort, _ := net.SplitHostPort(noLeakProxy)
	profile := fmt.Sprintf(`(version 1)(allow default)
(deny network-outbound (remote ip) (with send-signal SIGKILL))
(allow network-outbound (remote ip "localhost:%s") (remote ip "localhost:%s"))`, ingPort, proxyPort)
	child := func(mode string) ([]byte, error) {
		cmd := exec.Command("sandbox-exec", "-p", profile, os.Args[0], "-test.run=^TestTunnelOpensNoDirectSocket$", "-test.v")
		cmd.Env = append(os.Environ(), "VB_NOLEAK="+mode, "VB_NOLEAK_CFG="+string(cfg))
		return cmd.CombinedOutput()
	}
	if out, err := child("tunnel"); err != nil {
		t.Fatalf("proxy through the tunnel: %v\n%s", err, out)
	}
	if out, err := child("direct"); err == nil || !strings.Contains(err.Error(), "killed") {
		t.Fatalf("control: the direct proxy was not caught: %v\n%s", err, out)
	}
}

func noLeakChild(t *testing.T, mode string) {
	var tun *vpclient.Config
	if mode == "tunnel" {
		tun = &vpclient.Config{}
		if err := json.Unmarshal([]byte(os.Getenv("VB_NOLEAK_CFG")), tun); err != nil {
			t.Fatal(err)
		}
	}
	ch := make(chan State, 16)
	go RunProxy(context.Background(), noLeakProxy, nil, ch, "test", true, "", tun)
	for s := range ch {
		if s.Type == "ready" {
			break
		}
		if s.Stopped {
			t.Fatal(s.State)
		}
	}
	px, _ := url.Parse("http://" + noLeakProxy)
	hc := &http.Client{Transport: &http.Transport{Proxy: http.ProxyURL(px)}, Timeout: 30 * time.Second}
	r, err := hc.Get("http://no-such-site-vb-test-42.ton/") // resolve goes to the egress; DHT pings run meanwhile
	if err != nil {
		t.Fatal(err)
	}
	r.Body.Close()
	if r.StatusCode != http.StatusBadGateway {
		t.Fatalf("status %d", r.StatusCode)
	}
	time.Sleep(2 * time.Second) // background DHT traffic
	if mode != "tunnel" {
		t.Fatal("direct proxy still alive")
	}
}
