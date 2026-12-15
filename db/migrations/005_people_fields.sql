-- حقول إضافية للمخدوم: البلد، أب الاعتراف، تاريخ الميلاد — وتاريخ ميلاد الخادم
alter table people add column if not exists country text;
alter table people add column if not exists father_of_confession text;
alter table people add column if not exists birth_date date;
alter table servants add column if not exists birth_date date;
