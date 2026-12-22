package tonsite

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

// The proxy must not add headers that tell a site which app or proxy the visitor uses.
func TestNoIdentifyingHeaders(t *testing.T) {
	var got http.Header
	site := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { got = r.Header.Clone() }))
	defer site.Close()
	req := httptest.NewRequest(http.MethodGet, site.URL+"/", nil)
	req.Header.Set("User-Agent", "Mozilla/5.0 (iPhone)")
	(&proxy{version: "ViperBrowser"}).ServeHTTP(httptest.NewRecorder(), req)
	if got == nil {
		t.Fatal("request did not reach the site")
	}
	for _, h := range []string{"X-Tonutils-Proxy", "X-Forwarded-For"} {
		if v := got.Get(h); v != "" {
			t.Errorf("%s leaked: %q", h, v)
		}
	}
	if got.Get("User-Agent") != "Mozilla/5.0 (iPhone)" {
		t.Errorf("User-Agent changed: %q", got.Get("User-Agent"))
	}
}
