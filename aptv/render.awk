# Settings first line: FCC replay weekly. The remaining lines are ordered +/- channel names.
NR==FNR {
    if (FNR==1) {replay=0;next}
    key=substr($0,2)
    if (substr($0,1,1)=="-") muted[key]=1
    if (substr($0,1,1)=="+") pri[key]=++k
    next
}
/^#EXTM3U/ {print;next}
/^#EXTINF/ {
    row=$0; key=$0; sub(/^.*",/,"",key)
    if (!replay) sub(/ catchup="default" catchup-days="5" catchup-source="[^"]*"/,"",row)
    next
}
/^http:/ {
    if (muted[key]) next
    if ($0 !~ /^http:\/\/[a-z0-9.]+:4022\/(udp|rtp)\/239\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+$/) {bad=1;next}
    sub(/^http:\/\/[a-z0-9.]+/,"http://" lan)
    pair=row "\n" $0 "\n"
    if (pri[key]) top[pri[key]]=top[pri[key]] pair
    else rest=rest pair
    n++
}
END {
    if (!n || bad || !lan) exit 1
    for(i=1;i<=k;i++) printf "%s",top[i]
    printf "%s",rest
}
