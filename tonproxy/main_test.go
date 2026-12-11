package main

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"strings"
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
	start(18790)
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
	for _, h := range hosts {
		code, body := get(t, 18790, h)
		if len(body) > 300 && code == 200 {
			body = body[:300]
		}
		t.Logf("%s -> %d %q", h, code, body)
	}
}
