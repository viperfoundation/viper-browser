package main

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"sync"
	"testing"
	"time"
)

func TestClassify(t *testing.T) {
	if !strings.Contains(classify("a.ton", "failed to connect to site: domain a.ton resolve err: no such dns record"), "no TON Site record") {
		t.Fatal("no-record")
	}
	if !strings.Contains(classify("a.ton", "TON Site a.ton is not responding."), "not answering") {
		t.Fatal("offline")
	}
}

// The CONNECT front is the TON-only rule: WebKit reaches only *.ton/.adnl/.bag on port 80, and nothing sent
// inside an allowed tunnel makes the TON proxy behind it fetch another host.
func TestFrontTONOnly(t *testing.T) {
	var mu sync.Mutex
	var seen []string // hosts the TON proxy was asked for
	back := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		seen = append(seen, r.Host, r.URL.Host)
		mu.Unlock()
		io.WriteString(w, "ok")
	}))
	defer back.Close()
	l, _ := net.Listen("tcp", "127.0.0.1:0")
	port := l.Addr().(*net.TCPAddr).Port
	l.Close()
	go runFront(port, back.Listener.Addr().(*net.TCPAddr).Port)

	send := func(raw string) (*http.Response, net.Conn, *bufio.Reader) {
		var c net.Conn
		var err error
		for i := 0; i < 50; i++ {
			if c, err = net.Dial("tcp", fmt.Sprintf("127.0.0.1:%d", port)); err == nil {
				break
			}
			time.Sleep(20 * time.Millisecond)
		}
		if err != nil {
			t.Fatal(err)
		}
		c.SetDeadline(time.Now().Add(5 * time.Second))
		io.WriteString(c, raw)
		br := bufio.NewReader(c)
		r, err := http.ReadResponse(br, nil)
		if err != nil {
			t.Fatalf("%q: %v", raw, err)
		}
		return r, c, br
	}
	connect := func(target string) (*http.Response, net.Conn, *bufio.Reader) {
		return send(fmt.Sprintf("CONNECT %s HTTP/1.1\r\nHost: %s\r\n\r\n", target, target))
	}

	for _, target := range []string{"example.com:80", "a.ton:443", "a.ton.example.com:80", "a.ton.:80", "a.tonx:80",
		"127.0.0.1:80", "[::1]:80", "a.ton", "ton:80", "example.com:443"} {
		r, c, _ := connect(target)
		c.Close()
		if r.StatusCode == http.StatusOK {
			t.Errorf("CONNECT %s allowed", target)
		}
	}
	if r, c, _ := send("GET http://a.ton/ HTTP/1.1\r\nHost: a.ton\r\n\r\n"); r.StatusCode == http.StatusOK {
		t.Error("plain proxy request allowed; only CONNECT may pass")
	} else {
		c.Close()
	}
	for _, target := range []string{"a.ton:80", "UTILS.TON:80", "x.adnl:80", "y.bag:80"} {
		r, c, _ := connect(target)
		c.Close()
		if r.StatusCode != http.StatusOK {
			t.Errorf("CONNECT %s refused: %d", target, r.StatusCode)
		}
	}
	mu.Lock()
	if len(seen) != 0 {
		t.Errorf("CONNECT alone reached the TON proxy: %v", seen)
	}
	seen = nil
	mu.Unlock()

	for _, inner := range []string{
		"GET http://example.com/x HTTP/1.1\r\nHost: example.com\r\n\r\n",
		"GET https://example.com/x HTTP/1.1\r\nHost: example.com\r\n\r\n",
		"GET /x HTTP/1.1\r\nHost: example.com\r\n\r\n",
		"GET /x HTTP/1.1\r\nHost: a.ton\r\nX-Forwarded-Host: example.com\r\n\r\n",
		"CONNECT example.com:443 HTTP/1.1\r\nHost: example.com:443\r\n\r\n",
	} {
		_, c, br := connect("a.ton:80")
		io.WriteString(c, inner)
		http.ReadResponse(br, nil)
		c.Close()
	}
	mu.Lock()
	defer mu.Unlock()
	if len(seen) == 0 {
		t.Fatal("no request inside the tunnel reached the TON proxy; the check below proves nothing")
	}
	for _, h := range seen {
		if hn, _, err := net.SplitHostPort(h); err == nil {
			h = hn
		}
		if h != "a.ton" {
			t.Errorf("TON proxy was asked for %q from inside an a.ton tunnel", h)
		}
	}
}

func get(t *testing.T, port int, host string) (int, string) {
	c, err := net.Dial("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		t.Fatal(err)
	}
	defer c.Close()
	c.SetDeadline(time.Now().Add(150 * time.Second))
	fmt.Fprintf(c, "CONNECT %s:80 HTTP/1.1\r\nHost: %s:80\r\n\r\n", host, host)
	br := bufio.NewReader(c)
	r, err := http.ReadResponse(br, nil)
	if err != nil || r.StatusCode != 200 {
		t.Fatalf("connect %v %v", r, err)
	}
	fmt.Fprintf(c, "GET / HTTP/1.1\r\nHost: %s\r\n\r\n", host)
	r, err = http.ReadResponse(br, nil)
	if err != nil {
		t.Fatal(err)
	}
	b, _ := io.ReadAll(r.Body)
	return r.StatusCode, string(b)
}

// Live network test: VB_LIVE=1 go test -run Live -v
func TestLive(t *testing.T) {
	if os.Getenv("VB_LIVE") == "" {
		t.Skip("VB_LIVE not set")
	}
	t0 := time.Now()
	start(18790, os.Getenv("VB_TUNNEL"))
	defer func() { t.Logf("total %v", time.Since(t0)) }()
	for i := 0; getStatus() != "ready"; i++ {
		if i > 120 || strings.HasPrefix(getStatus(), "error") {
			t.Fatal(getStatus())
		}
		time.Sleep(time.Second)
	}
	c, _ := net.Dial("tcp", "127.0.0.1:18790")
	fmt.Fprintf(c, "CONNECT example.com:80 HTTP/1.1\r\nHost: example.com:80\r\n\r\n")
	if r, err := http.ReadResponse(bufio.NewReader(c), nil); err != nil || r.StatusCode != http.StatusForbidden {
		t.Fatalf("clearnet must be refused: %v %v", r, err)
	}
	c.Close()
	hosts := []string{"utils.ton", "vipermessenger.ton", "no-such-site-vb-test-42.ton"}
	if v := os.Getenv("VB_HOSTS"); v != "" {
		hosts = strings.Split(v, ",")
	}
	t.Logf("ready after start")
	for _, h := range hosts {
		t0 := time.Now()
		code, body := get(t, 18790, h)
		t.Logf("%s took %v", h, time.Since(t0))
		if len(body) > 300 && code == 200 {
			body = body[:300]
		}
		t.Logf("%s -> %d %q", h, code, body)
	}
}
