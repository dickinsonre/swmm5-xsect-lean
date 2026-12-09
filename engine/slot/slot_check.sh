# prints peak head (max HGL, m) at J0..J4, flooding, % not converging and continuity for one run
# usage: sh slot_check.sh <engine> <inp> <dir>
$1 $2 $3/s.rpt $3/s.out > /dev/null
heads=$(grep -a -A14 "Node Depth Summary" $3/s.rpt | grep -E "^  J[0-4] " | awk '{printf "%s ", $5}')
echo "max HGL J0-J4: $heads| flooding $(grep -a 'Flooding Loss' $3/s.rpt | head -1 | awk '{print $NF}') ML | not converging $(grep -a 'Not Converging' $3/s.rpt | awk '{print $NF}') % | continuity $(grep -a -A14 'Flow Routing Continuity' $3/s.rpt | grep 'Continuity Error' | awk '{print $NF}') %"
