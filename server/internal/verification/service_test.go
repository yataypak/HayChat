package verification

import "testing"

func TestRemoteIPUsesSocketPeer(t *testing.T) {
	if got := RemoteIP("203.0.113.8:4321"); got != "203.0.113.8" { t.Fatalf("got %q", got) }
	if got := RemoteIP("[2001:db8::1]:443"); got != "2001:db8::1" { t.Fatalf("got %q", got) }
	if got := RemoteIP("not-an-address"); got != "not-an-address" { t.Fatalf("got %q", got) }
}
