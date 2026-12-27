# Convert only validated telecom multicast records to local live URLs.
function attr(k, a) {
    if (!match($0, k "=\"[^\"]*\"")) return ""
    a=substr($0,RSTART+length(k)+2,RLENGTH-length(k)-3)
    if (length(a)>200 || a ~ /[[:cntrl:]<>\\]/) bad=1
    return a
}
BEGIN {
    print "#EXTM3U x-tvg-url=\"https://epg.gotonas.com/t.xml.gz\""
}
{ sub(/\r$/, ""); if (length($0)>4096) bad=1 }
NR==1 { if ($0 !~ /^#EXTM3U( |$)/) bad=1; next }
/^#EXTINF:/ {
    if (pending) bad=1
    pending=1
    name=attr("tvg-name"); id=attr("tvg-id"); group=attr("group-title"); logo=attr("tvg-logo")
    if (!length(name)) bad=1
    if (!length(id)) id=name
    if (logo !~ /^https:\/\/iptv\.gotonas\.com\/logo\// || logo ~ /[?#]/) logo=""
    next
}
/^#/ || /^$/ {next}
{
    if (!pending || $0 !~ /^http:\/\/192\.168\.100\.1:4022\/(udp|rtp)\/239\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+$/) {bad=1; next}
    pending=0
    sub(/^http:\/\/192\.168\.100\.1:4022/,"")
    split($0,p,"/"); split(p[3],v,/[.:]/)
    for (j=2;j<=4;j++) if (v[j] ~ /^0[0-9]/ || length(v[j])>3 || v[j]+0>255) bad=1
    if (length(v[5])>5 || v[5] ~ /^0/ || v[5]+0<1 || v[5]+0>65535) bad=1
    if (seen[p[3]]++) next
    printf "#EXTINF:-1 tvg-id=\"%s\" tvg-name=\"%s\" tvg-logo=\"%s\" group-title=\"%s\",%s\nhttp://relay.invalid:4022%s\n", id,name,logo,group,name,$0
    n++
}
END {if (bad || pending || n<80 || n>500) exit 1}
