-- تقرير أعداد الصفوف في الجداول المتأثرة (بيتشاف قبل وبعد حذف الحسابات)
select 'servants_all' as what, count(*)::int as rows from servants
union all select 'servants_active', count(*)::int from servants where is_active
union all select 'servants_non_owner', count(*)::int from servants where role <> 'owner'
union all select 'branches', count(*)::int from branches
union all select 'places', count(*)::int from places
union all select 'people', count(*)::int from people
union all select 'campaigns', count(*)::int from campaigns
union all select 'place_servants', count(*)::int from place_servants
union all select 'assignments', count(*)::int from assignments
union all select 'visits', count(*)::int from visits
union all select 'visit_people', count(*)::int from visit_people
union all select 'attendance_days', count(*)::int from attendance_days
union all select 'attendance', count(*)::int from attendance
union all select 'place_location_changes', count(*)::int from place_location_changes
order by 1;
