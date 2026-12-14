#!/usr/bin/env bash
# اختبار القبول الخمسة على الـAPI. شغّله على داتابيز فاضية/متعمّلة بالـseed
# مثال:  API=http://127.0.0.1:8787 bash scripts/acceptance.sh
set -u
API="${API:-http://127.0.0.1:8787}"
CAMPAIGN="55555555-5555-4555-8555-000000000001"
PLACE1="33333333-3333-4333-8333-000000000001"
PLACE3="33333333-3333-4333-8333-000000000003"
ok=0; bad=0
check() { # check "الوصف" "المتوقع" "الفعلي"
  if [ "$2" = "$3" ]; then echo "  ✔ $1"; ok=$((ok+1)); else echo "  ✘ $1 (متوقع $2، طلع $3)"; bad=$((bad+1)); fi
}
login() { curl -s -X POST "$API/api/login" -H 'Content-Type: application/json' \
  -d "{\"username\":\"$1\",\"password\":\"$2\"}" | jq -r '.token // empty'; }

echo "١) الخادم يشوف أماكنه هو بس"
MINA=$(login mina 'Mina@2026')
check "دخول مينا" "yes" "$([ -n "$MINA" ] && echo yes || echo no)"
HOME1=$(curl -s "$API/api/home" -H "Authorization: Bearer $MINA")
check "عدد أماكن مينا" "2" "$(echo "$HOME1" | jq -r '.campaigns[0].places_total')"
check "لسه كام" "2" "$(echo "$HOME1" | jq -r '.campaigns[0].places_left')"
MINEPLACES=$(curl -s "$API/api/places?campaign_id=$CAMPAIGN" -H "Authorization: Bearer $MINA" | jq -r '.places | length')
check "قايمة أماكنه" "2" "$MINEPLACES"

echo "٢) مكان مش بتاعه بيترفض من غير داتا"
CODE=$(curl -s -o /tmp/acc_out.json -w '%{http_code}' "$API/api/places/$PLACE3?campaign_id=$CAMPAIGN" -H "Authorization: Bearer $MINA")
check "كود الرد" "404" "$CODE"
check "الرد فيه داتا؟" "error" "$(jq -r 'keys|join(",")' /tmp/acc_out.json)"
check "مفيش عنوان في الرد" "no" "$(grep -q 'شقة تجريبية' /tmp/acc_out.json && echo yes || echo no)"
CODE=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API/api/visits" -H "Authorization: Bearer $MINA" \
  -H 'Content-Type: application/json' -d "{\"campaign_id\":\"$CAMPAIGN\",\"place_id\":\"$PLACE3\",\"client_id\":\"acc-1\",\"present_person_ids\":[]}")
check "تسجيل زيارة على مكان مش بتاعه" "404" "$CODE"
CODE=$(curl -s -o /dev/null -w '%{http_code}' "$API/api/home")
check "من غير توكن" "401" "$CODE"

echo "٣) تبديل الحساب على نفس الجهاز"
PETER=$(login peter 'Peter@2026')
check "أماكن بيتر" "3" "$(curl -s "$API/api/home" -H "Authorization: Bearer $PETER" | jq -r '.campaigns[0].places_total')"
check "توكن مينا مش بيفتح شقة بيتر" "404" "$(curl -s -o /dev/null -w '%{http_code}' "$API/api/places/$PLACE3?campaign_id=$CAMPAIGN" -H "Authorization: Bearer $MINA")"

echo "٤) الأمين يشوف كل حاجة ويفتح حملة ويسند"
ADMIN=$(login admin 'Admin@2026')
check "كل أماكن الفرع" "5" "$(curl -s "$API/api/places?campaign_id=$CAMPAIGN" -H "Authorization: Bearer $ADMIN" | jq -r '.places | length')"
NEW=$(curl -s -X POST "$API/api/campaigns" -H "Authorization: Bearer $ADMIN" -H 'Content-Type: application/json' \
  -d '{"name":"افتقاد اختبار","starts_on":"2026-12-15","ends_on":"2026-12-30","branch_id":"11111111-1111-4111-8111-111111111111"}' | jq -r '.campaign.id // empty')
check "فتح حملة" "yes" "$([ -n "$NEW" ] && echo yes || echo no)"
CODE=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API/api/assignments" -H "Authorization: Bearer $ADMIN" -H 'Content-Type: application/json' \
  -d "{\"campaign_id\":\"$NEW\",\"place_id\":\"$PLACE1\",\"servant_id\":\"22222222-2222-4222-8222-000000000003\"}")
check "إسناد مكان" "201" "$CODE"
check "بيتر بقى عنده حملتين" "2" "$(curl -s "$API/api/home" -H "Authorization: Bearer $PETER" | jq -r '.campaigns | length')"

echo "٥) الحملة المقفولة ماينفعش تتسجل"
CODE=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API/api/campaigns/$CAMPAIGN/close" -H "Authorization: Bearer $ADMIN")
check "قفل الحملة" "200" "$CODE"
CODE=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API/api/visits" -H "Authorization: Bearer $MINA" \
  -H 'Content-Type: application/json' -d "{\"campaign_id\":\"$CAMPAIGN\",\"place_id\":\"$PLACE1\",\"client_id\":\"acc-2\",\"present_person_ids\":[]}")
check "زيارة بعد القفل" "409" "$CODE"

echo
echo "النتيجة: $ok عدّت، $bad فشلت"
[ "$bad" -eq 0 ]
