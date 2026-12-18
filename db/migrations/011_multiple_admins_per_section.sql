-- الفرع ممكن يكون ليه أكتر من أمين على نفس القسم (زي ما الشاشة بتقول).
-- القيد القديم كان بيمنع الأمين التاني على نفس (الفرع + القسم) ويرجّع 500،
-- فبيتشال خالص. اللي بيمنع التكرار الحقيقي هو اليوزرنيم (servants_username_key).
drop index if exists servants_one_admin_per_section;
drop index if exists servants_one_admin_per_branch;
