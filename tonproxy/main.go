package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"html"
	"io"
	"net"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/rs/zerolog"
	"github.com/viperfoundation/viper-proxy/client"
	proxy "viperbrowser/tonproxy/tonsite"
)

func main() {}

var (
	mu     sync.Mutex
	status = "idle"
	once   sync.Once
)

func setStatus(s string) { mu.Lock(); status = s; mu.Unlock() }

//export VBStatus
func VBStatus() *C.char { return C.CString(getStatus()) }

//export VBStart
func VBStart(port C.ushort) { start(int(port), "") }

// VBStartTunnel is VBStart with Viper Proxy on: tunnel is a client.Config as JSON (ingress, egress and their keys).
//
//export VBStartTunnel
func VBStartTunnel(port C.ushort, tunnel *C.char) { start(int(port), C.GoString(tunnel)) }

// start runs a CONNECT front on p for WebKit and the TON proxy behind it on p+1.
// A non-empty tunnel JSON routes all TON traffic through Viper Proxy; a bad config is an error, never a silent direct fallback.
func start(p int, tunnel string) {
	once.Do(func() {
		zerolog.SetGlobalLevel(zerolog.WarnLevel)
		go runFront(p, p+1)
		go func() {
			ch := make(chan proxy.State, 16)
			go func() {
				for s := range ch {
					if s.Type == "ready" {
						setStatus("ready")
					} else if s.Stopped {
						setStatus("error: " + s.State)
					} else {
						setStatus("starting: " + s.State)
					}
				}
			}()
			setStatus("starting")
			var tun *client.Config
			if tunnel != "" {
				tun = &client.Config{}
				if err := json.Unmarshal([]byte(tunnel), tun); err != nil || tun.Egress == "" {
					setStatus("error: Viper Proxy config is not valid")
					return
				}
			}
			// blockHttp=true: the proxy only ever reaches .ton/.adnl/.bag, never clearnet.
			err := proxy.RunProxy(context.Background(), fmt.Sprintf("127.0.0.1:%d", p+1), nil, ch, "ViperBrowser", true, "", tun)
			if err != nil {
				setStatus("error: " + err.Error())
			}
		}()
	})
}

func getStatus() string { mu.Lock(); defer mu.Unlock(); return status }

func tonHost(h string) bool {
	h = strings.ToLower(h)
	return strings.HasSuffix(h, ".ton") || strings.HasSuffix(h, ".adnl") || strings.HasSuffix(h, ".bag")
}

func runFront(port, backend int) {
	back, _ := url.Parse(fmt.Sprintf("http://127.0.0.1:%d", backend))
	tr := &http.Transport{Proxy: http.ProxyURL(back), ResponseHeaderTimeout: 90 * time.Second}
	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		setStatus("error: front listen: " + err.Error())
		return
	}
	http.Serve(ln, http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		host, p, _ := net.SplitHostPort(r.Host)
		if r.Method != http.MethodConnect || !tonHost(host) || p != "80" {
			http.Error(w, "only http://*.ton is allowed", http.StatusForbidden)
			return
		}
		hj, ok := w.(http.Hijacker)
		if !ok {
			return
		}
		conn, rw, err := hj.Hijack()
		if err != nil {
			return
		}
		defer conn.Close()
		rw.WriteString("HTTP/1.1 200 Connection established\r\n\r\n")
		rw.Flush()
		serveTunnel(conn, rw.Reader, host, tr)
	}))
}

// serveTunnel reads plain HTTP requests from WebKit's CONNECT tunnel and forwards them as absolute-form requests.
func serveTunnel(conn net.Conn, br *bufio.Reader, host string, tr *http.Transport) {
	for {
		req, err := http.ReadRequest(br)
		if err != nil || req.Method == http.MethodConnect { // a tunnel inside the tunnel is never a request to the site
			return
		}
		req.URL.Scheme, req.URL.Host, req.RequestURI = "http", host, ""
		req.Host = host
		resp, err := tr.RoundTrip(req)
		if err != nil {
			resp = errorPage(host, err.Error())
		} else if resp.StatusCode == http.StatusBadGateway {
			b, _ := io.ReadAll(io.LimitReader(resp.Body, 8192))
			resp.Body.Close()
			resp = errorPage(host, string(b))
		}
		werr := resp.Write(conn)
		resp.Body.Close()
		if werr != nil || req.Close || resp.Close {
			return
		}
	}
}

func classify(host, detail string) string {
	d := strings.ToLower(detail)
	switch {
	case strings.Contains(d, "no such record") || strings.Contains(d, "no such dns record") || strings.Contains(d, "failed to resolve domain"):
		return host + " has no TON Site record yet"
	case strings.Contains(d, "not responding") || strings.Contains(d, "in dht") || strings.Contains(d, "connect to rldp") || strings.Contains(d, "connect to site") || strings.Contains(d, "deadline"):
		return host + ": site server is not answering"
	}
	return host + ": TON proxy error"
}

func errorPage(host, detail string) *http.Response {
	title := classify(host, detail)
	body := fmt.Sprintf(`<!doctype html><meta name="viewport" content="width=device-width"><title>%s</title><body style="font:16px -apple-system;padding:24px"><h3 id="vb-error">%s</h3><pre style="white-space:pre-wrap;color:#888;font-size:12px">%s</pre>`,
		html.EscapeString(title), html.EscapeString(title), html.EscapeString(detail))
	return &http.Response{
		StatusCode: http.StatusBadGateway, ProtoMajor: 1, ProtoMinor: 1,
		Header:        http.Header{"Content-Type": {"text/html; charset=utf-8"}, "X-Vb-Error": {title}},
		Body:          io.NopCloser(strings.NewReader(body)),
		ContentLength: int64(len(body)),
	}
}
