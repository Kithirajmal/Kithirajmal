#!/usr/bin/env bash
# Builds assets/activity.svg from the public contribution calendar of a GitHub user.
# No token needed. Usage: scripts/gen-activity.sh [username] [output.svg]
set -euo pipefail
USER_NAME="${1:-Kithirajmal}"
OUT="${2:-assets/activity.svg}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

curl -fsSL "https://github.com/users/${USER_NAME}/contributions" -o "$tmp/c.html"

# "row col date level" (row = weekday 0..6 from Sunday, col = week index)
grep -o '<td[^>]*>' "$tmp/c.html" | grep 'data-date' \
  | sed -E 's/.*data-date="([^"]+)" id="contribution-day-component-([0-9]+)-([0-9]+)" data-level="([0-9])".*/\2 \3 \1 \4/' > "$tmp/cells.txt"
# "row col count"
grep -o '<tool-tip[^>]*>[^<]*</tool-tip>' "$tmp/c.html" \
  | sed -E 's/.*for="contribution-day-component-([0-9]+)-([0-9]+)".*>([0-9A-Za-z]+) contribution.*/\1 \2 \3/' \
  | sed -E 's/ No$/ 0/' > "$tmp/tips.txt"

[ -s "$tmp/cells.txt" ] || { echo "no contribution data found" >&2; exit 1; }

awk -v updated="$(date -u +%Y-%m-%d)" '
function esc(s){return s}
BEGIN{
  split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", M, " ")
  col[0]="#121a33"; col[1]="#164e63"; col[2]="#0e7490"; col[3]="#22d3ee"; col[4]="#a78bfa"
  X0=84; Y0=132; P=20; S=16
}
FNR==NR { n[$1" "$2]=$3; next }
{
  r=$1; c=$2; d=$3; l=$4; cnt=n[r" "c]+0
  if(c>maxc) maxc=c
  rect[++k]="<rect x=\"" X0+c*P "\" y=\"" Y0+r*P "\" width=\"" S "\" height=\"" S "\" rx=\"4\" fill=\"" col[l] "\"/>"
  total+=cnt; if(cnt>0) active++; if(cnt>best) best=cnt
  key=sprintf("%05d%d", c, r); day[key]=cnt
  if(r==0){ m=substr(d,6,2)+0; if(m!=lastm){ if(nl>0 && c-lc<3) nl--; lc=c; label[++nl]="<text x=\"" X0+c*P "\" y=\"" Y0-12 "\" font-size=\"12\" fill=\"#94a3b8\">" M[m] "</text>"; lastm=m } }
}
END{
  # longest streak in chronological order
  nk=0; for(key in day) keys[++nk]=key
  # simple insertion sort (keys are zero-padded)
  for(i=2;i<=nk;i++){v=keys[i]; j=i-1; while(j>0 && keys[j]>v){keys[j+1]=keys[j]; j--} keys[j+1]=v}
  for(i=1;i<=nk;i++){ if(day[keys[i]]>0){run++; if(run>streak) streak=run} else run=0 }
  W=1200; H=330
  print "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 " W " " H "\" role=\"img\" aria-labelledby=\"t d\">"
  print "<title id=\"t\">Activity, last 12 months</title>"
  print "<desc id=\"d\">Contribution heatmap for the last 12 months. " total " contributions on " active " active days, longest streak " streak (streak==1?" day":" days") ", busiest day " best (best==1?" contribution":" contributions") ". Updated " updated ".</desc>"
  print "<defs><linearGradient id=\"bg\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\"><stop offset=\"0\" stop-color=\"#070b18\"/><stop offset=\"1\" stop-color=\"#0f1838\"/></linearGradient>"
  print "<linearGradient id=\"ac\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"0\"><stop offset=\"0\" stop-color=\"#22d3ee\"/><stop offset=\"1\" stop-color=\"#8b5cf6\"/></linearGradient></defs>"
  print "<rect width=\"" W "\" height=\"" H "\" rx=\"18\" fill=\"url(#bg)\"/>"
  print "<rect x=\"0.5\" y=\"0.5\" width=\"" W-1 "\" height=\"" H-1 "\" rx=\"18\" fill=\"none\" stroke=\"#22d3ee\" stroke-opacity=\"0.35\"/>"
  print "<g font-family=\"Segoe UI,system-ui,Helvetica,Arial,sans-serif\">"
  print "<text x=\"40\" y=\"58\" font-size=\"30\" font-weight=\"800\" letter-spacing=\"2\" fill=\"#f1f5f9\">BUILD HISTORY</text>"
  print "<rect x=\"42\" y=\"70\" width=\"90\" height=\"3\" rx=\"1.5\" fill=\"url(#ac)\"/>"
  print "<text x=\"40\" y=\"96\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"12\" letter-spacing=\"2\" fill=\"#64748b\">LAST 12 MONTHS · PUBLIC CONTRIBUTIONS</text>"
  # stats, right aligned
  split(total"|"active"|"streak"|"best, V, "|"); split("CONTRIBUTIONS|ACTIVE DAYS|LONGEST STREAK|BEST DAY", L, "|")
  for(i=1;i<=4;i++){ x=1160-(4-i)*170
    print "<text x=\"" x "\" y=\"58\" text-anchor=\"end\" font-size=\"32\" font-weight=\"800\" fill=\"" (i%2? "#22d3ee":"#a78bfa") "\">" V[i] "</text>"
    print "<text x=\"" x "\" y=\"80\" text-anchor=\"end\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"10\" letter-spacing=\"2\" fill=\"#94a3b8\">" L[i] "</text>" }
  print "</g>"
  print "<g font-family=\"ui-monospace,Consolas,monospace\">"
  for(i=1;i<=nl;i++) print label[i]
  print "<text x=\"40\" y=\"" Y0+1*P+13 "\" font-size=\"11\" fill=\"#64748b\">MON</text>"
  print "<text x=\"40\" y=\"" Y0+3*P+13 "\" font-size=\"11\" fill=\"#64748b\">WED</text>"
  print "<text x=\"40\" y=\"" Y0+5*P+13 "\" font-size=\"11\" fill=\"#64748b\">FRI</text>"
  print "</g>"
  for(i=1;i<=k;i++) print rect[i]
  # legend + stamp
  ly=H-22
  print "<g font-family=\"ui-monospace,Consolas,monospace\" font-size=\"11\" fill=\"#64748b\">"
  print "<text x=\"40\" y=\"" ly+3 "\">UPDATED " updated "</text>"
  print "<text x=\"" 1160-5*20-76 "\" y=\"" ly+3 "\" text-anchor=\"end\">LESS</text>"
  for(i=0;i<=4;i++) print "<rect x=\"" 1160-5*20-60+i*20 "\" y=\"" ly-10 "\" width=\"" S "\" height=\"" S "\" rx=\"4\" fill=\"" col[i] "\"/>"
  print "<text x=\"" 1160-60+6 "\" y=\"" ly+3 "\">MORE</text>"
  print "</g></svg>"
}' "$tmp/tips.txt" "$tmp/cells.txt" > "$OUT"
echo "wrote $OUT"
