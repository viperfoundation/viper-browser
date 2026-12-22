package tonsite

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"strings"
	"sync"
	"testing"
	"time"

	vpclient "github.com/viperfoundation/viper-proxy/client"
	"github.com/viperfoundation/viper-proxy/tlsx"
)

// Measurement run for the Viper Proxy report (not part of the normal suite):
//
//	VB_BENCH_MODE=direct|tunnel VB_TUNNEL=cfg.json VB_SITES=a.ton,b.ton VB_N=20 VB_OUT=out.jsonl go test -run Bench -v ./tonsite
//	VB_BENCH_MODE=probe VB_SITES=... (which sites answer, in parallel)
func TestBench(t *testing.T) {
	mode := os.Getenv("VB_BENCH_MODE")
	if mode == "" {
		t.Skip("VB_BENCH_MODE not set")
	}
	var tun *vpclient.Config
	if mode == "tunnel" {
		b, err := os.ReadFile(os.Getenv("VB_TUNNEL"))
		if err != nil {
			t.Fatal(err)
		}
		tun = &vpclient.Config{}
		if err := json.Unmarshal(b, tun); err != nil {
			t.Fatal(err)
		}
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	ch := make(chan State, 16)
	t0 := time.Now()
	go RunProxy(ctx, "127.0.0.1:18799", nil, ch, "bench", true, "", tun)
	for s := range ch {
		if s.Type == "ready" {
			break
		}
		if s.Stopped {
			t.Fatal(s.State)
		}
	}
	ready := time.Since(t0)
	via := "direct"
	if Tunnel != nil {
		via = Tunnel.Via
	}
	t.Logf("ready in %v via %s", ready, via)
	px, _ := url.Parse("http://127.0.0.1:18799")
	hc := &http.Client{Transport: &http.Transport{Proxy: http.ProxyURL(px)}, Timeout: 60 * time.Second}
	get := func(site string) (time.Duration, int, int64, error) {
		t0 := time.Now()
		r, err := hc.Get("http://" + site + "/")
		if err != nil {
			return time.Since(t0), 0, 0, err
		}
		n, err := io.Copy(io.Discard, r.Body)
		r.Body.Close()
		return time.Since(t0), r.StatusCode, n, err
	}
	sites := strings.Split(os.Getenv("VB_SITES"), ",")
	if mode == "probe" {
		var wg sync.WaitGroup
		for _, s := range sites {
			wg.Add(1)
			go func(s string) {
				defer wg.Done()
				d, code, n, err := get(s)
				t.Logf("PROBE %s %d %d bytes %v %v", s, code, n, d.Round(time.Millisecond), err)
			}(s)
		}
		wg.Wait()
		return
	}
	out, err := os.OpenFile(os.Getenv("VB_OUT"), os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o644)
	if err != nil {
		t.Fatal(err)
	}
	defer out.Close()
	label := os.Getenv("VB_LABEL")
	n := 20
	fmt.Sscan(os.Getenv("VB_N"), &n)
	rec := func(site string, i int, d time.Duration, code int, bytes int64, err error) {
		e := ""
		if err != nil {
			e = err.Error()
		}
		json.NewEncoder(out).Encode(map[string]any{"label": label, "via": via, "site": site, "i": i, "ms": float64(d.Microseconds()) / 1000, "code": code, "bytes": bytes, "err": e, "ready_ms": ready.Milliseconds()})
	}
	var body int64
	for _, s := range sites {
		for i := 0; i <= n; i++ { // i = 0 is the cold load (resolve, DHT lookup, new circuit)
			d, code, b, err := get(s)
			body += b
			rec(s, i, d, code, b, err)
		}
	}
	if Tunnel != nil {
		json.NewEncoder(out).Encode(map[string]any{"label": label, "via": via, "stats": true, "body": body,
			"wire_out": Tunnel.WireOut.Load(), "wire_in": Tunnel.WireIn.Load(),
			"payload_out": Tunnel.PayloadOut.Load(), "payload_in": Tunnel.PayloadIn.Load(),
			"tcp_out": tlsx.TCPOut.Load(), "tcp_in": tlsx.TCPIn.Load(), "circuits": Tunnel.Circuits.Load()})
	}
}
