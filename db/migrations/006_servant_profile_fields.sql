-- حقول إضافية في حساب الخادم/الأمين: البلد وأب الاعتراف (تاريخ الميلاد موجود من 005)
alter table servants add column if not exists country text;
alter table servants add column if not exists father_of_confession text;
