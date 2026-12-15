-- كمالة بيانات الخادم/الأمين/المالك: الكلية والسنة الدراسية والبلد
alter table servants add column if not exists college text;
alter table servants add column if not exists study_year text;
alter table servants add column if not exists town text;
