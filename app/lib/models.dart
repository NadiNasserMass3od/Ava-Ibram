int _int(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

class User {
  User({
    required this.id,
    required this.name,
    required this.role,
    required this.branchName,
    this.username = '',
    this.phone,
    this.birthDate,
    this.country,
    this.fatherOfConfession,
    this.college,
    this.studyYear,
    this.section,
    this.mustChangePassword = false,
  });

  final String id;
  final String name;
  final String role;
  final String branchName;
  final String username;
  final String? phone;
  final String? birthDate;
  final String? country;
  final String? fatherOfConfession;
  final String? college;
  final String? studyYear;

  /// القسم اللي الحساب مقفول عليه: أولاد / بنات (المالك وأمين الخدمة = null)
  final String? section;
  final bool mustChangePassword;

  bool get isAdmin => role == 'service_admin' || role == 'branch_admin';

  String get sectionLabel => section == 'girls' ? 'قسم البنات' : (section == 'boys' ? 'قسم الأولاد' : '');

  String get roleLabel {
    switch (role) {
      case 'owner':
        return 'المالك';
      case 'service_admin':
        return 'أمين الخدمة';
      case 'branch_admin':
        return 'أمين فرع';
      case 'priest':
        return 'كاهن أمين مساعد';
      default:
        return 'خادم';
    }
  }

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        role: '${j['role'] ?? 'servant'}',
        branchName: '${j['branch_name'] ?? ''}',
        username: '${j['username'] ?? ''}',
        phone: j['phone'] as String?,
        birthDate: (j['birth_date'] as String?)?.split('T').first,
        country: j['country'] as String?,
        fatherOfConfession: j['father_of_confession'] as String?,
        college: j['college'] as String?,
        studyYear: j['study_year'] as String?,
        section: j['section'] as String?,
        mustChangePassword: j['must_change_password'] == true,
      );
}

class Campaign {
  Campaign({
    required this.id,
    required this.name,
    required this.startsOn,
    required this.endsOn,
    required this.placesTotal,
    required this.placesDone,
    required this.placesLeft,
    required this.percent,
    this.servantsCount = 0,
    this.ended = false,
    this.visitsOpen = true,
  });

  final String id;
  final String name;
  final String startsOn;
  final String endsOn;
  final int placesTotal;
  final int placesDone;
  final int placesLeft;
  final int percent;
  final int servantsCount;
  final bool ended;
  final bool visitsOpen;

  factory Campaign.fromJson(Map<String, dynamic> j) => Campaign(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        startsOn: '${j['starts_on'] ?? ''}'.split('T').first,
        endsOn: '${j['ends_on'] ?? ''}'.split('T').first,
        placesTotal: _int(j['places_total']),
        placesDone: _int(j['places_done']),
        placesLeft: _int(j['places_left']),
        percent: _int(j['percent']),
        servantsCount: _int(j['servants_count']),
        ended: j['ended'] == true,
        visitsOpen: j['visits_open'] != false,
      );
}

class PlaceSummary {
  PlaceSummary({
    required this.id,
    required this.address,
    this.floor,
    this.apartmentNo,
    required this.peopleCount,
    required this.done,
    this.servantName,
    this.companions,
  });

  final String id;
  final String address;
  final String? floor;
  final String? apartmentNo;
  final int peopleCount;
  final bool done;
  final String? servantName;
  final String? companions;

  factory PlaceSummary.fromJson(Map<String, dynamic> j) => PlaceSummary(
        id: '${j['id']}',
        address: '${j['address'] ?? ''}',
        floor: j['floor'] as String?,
        apartmentNo: j['apartment_no'] as String?,
        peopleCount: _int(j['people_count']),
        done: j['done'] == true || j['visited_at'] != null,
        servantName: j['servant_name'] as String?,
        companions: j['companions'] as String?,
      );
}

class Person {
  Person({required this.id, required this.name, this.phone});
  final String id;
  final String name;
  final String? phone;

  factory Person.fromJson(Map<String, dynamic> j) =>
      Person(id: '${j['id']}', name: '${j['name'] ?? ''}', phone: j['phone'] as String?);
}

class VisitInfo {
  VisitInfo({this.visitedAt, this.notes, this.present = const []});
  final String? visitedAt;
  final String? notes;
  final List<String> present;

  factory VisitInfo.fromJson(Map<String, dynamic> j) => VisitInfo(
        visitedAt: j['visited_at'] as String?,
        notes: j['notes'] as String?,
        present: (j['present'] is List) ? (j['present'] as List).map((e) => '$e').toList() : const [],
      );
}

class PlaceDetail {
  PlaceDetail({
    required this.id,
    required this.address,
    this.buildingNo,
    this.floor,
    this.apartmentNo,
    this.lat,
    this.lon,
    this.accuracyM,
    this.notes,
    this.assignmentId,
    this.assigned = false,
    this.servantName,
    required this.people,
    this.lastVisit,
    required this.campaignName,
    required this.campaignStatus,
    this.companions,
    this.campaignEnded = false,
    this.visitsOpen = true,
  });

  final String id;
  final String address;
  final String? buildingNo;
  final String? floor;
  final String? apartmentNo;
  final double? lat;
  final double? lon;
  final double? accuracyM;
  final String? notes;
  final String? assignmentId;
  final bool assigned;
  final String? servantName;
  final List<Person> people;
  final VisitInfo? lastVisit;
  final String campaignName;
  final String campaignStatus;
  final String? companions;
  final bool campaignEnded;
  final bool visitsOpen;

  bool get hasLocation => lat != null && lon != null;
  bool get isAssigned => assigned;

  /// التسجيل مفتوح طول ما الافتقاد مفتوحة وتاريخها ماعدّاش
  bool get campaignOpen => campaignStatus == 'open' && !campaignEnded;

  factory PlaceDetail.fromJson(Map<String, dynamic> j) {
    final place = (j['place'] as Map).cast<String, dynamic>();
    final campaign = (j['campaign'] as Map?)?.cast<String, dynamic>();
    return PlaceDetail(
      id: '${place['id']}',
      address: '${place['address'] ?? ''}',
      buildingNo: place['building_no'] as String?,
      floor: place['floor'] as String?,
      apartmentNo: place['apartment_no'] as String?,
      lat: place['lat'] == null ? null : (place['lat'] as num).toDouble(),
      lon: place['lon'] == null ? null : (place['lon'] as num).toDouble(),
      accuracyM: place['accuracy_m'] == null ? null : (place['accuracy_m'] as num).toDouble(),
      notes: place['notes'] as String?,
      assignmentId: place['assignment_id'] as String?,
      assigned: place['assigned'] != false,
      servantName: place['servant_name'] as String?,
      people: ((j['people'] as List?) ?? const [])
          .map((e) => Person.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      lastVisit: j['last_visit'] == null ? null : VisitInfo.fromJson((j['last_visit'] as Map).cast<String, dynamic>()),
      campaignName: '${campaign?['name'] ?? ''}',
      campaignStatus: '${campaign?['status'] ?? ''}',
      companions: place['companions'] as String?,
      campaignEnded: campaign?['ended'] == true,
      visitsOpen: campaign?['visits_open'] != false,
    );
  }
}

/// أرقام قسم واحد جوه الفرع (أولاد أو بنات)
class SectionStats {
  SectionStats({
    required this.section,
    this.places = 0,
    this.people = 0,
    this.servants = 0,
    this.admins = 0,
    this.campaigns = 0,
    this.visits = 0,
  });

  final String section;
  final int places;
  final int people;
  final int servants;
  final int admins;
  final int campaigns;
  final int visits;

  String get label => section == 'girls' ? 'بنات' : 'أولاد';

  factory SectionStats.fromJson(Map<String, dynamic> j) => SectionStats(
        section: '${j['section'] ?? 'boys'}',
        places: _int(j['places']),
        people: _int(j['people']),
        servants: _int(j['servants']),
        admins: _int(j['admins']),
        campaigns: _int(j['campaigns']),
        visits: _int(j['visits']),
      );
}

class BranchSummary {
  BranchSummary({
    required this.id,
    required this.name,
    this.responsibleName,
    this.phone,
    this.adminName,
    this.adminUsername,
    this.adminNames,
    this.adminsCount = 0,
    this.places = 0,
    this.people = 0,
    this.servants = 0,
    this.campaigns = 0,
    this.visits = 0,
    this.sections = const [],
  });

  final String id;
  final String name;
  final String? responsibleName;
  final String? phone;
  final String? adminName;
  final String? adminUsername;
  final String? adminNames;
  final int adminsCount;
  final int places;
  final int people;
  final int servants;
  final int campaigns;
  final int visits;
  final List<SectionStats> sections;

  bool get hasAdmin => adminsCount > 0 || (adminName != null && adminName!.isNotEmpty);

  factory BranchSummary.fromJson(Map<String, dynamic> j) => BranchSummary(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        responsibleName: j['responsible_name'] as String?,
        phone: j['phone'] as String?,
        adminName: j['admin_name'] as String?,
        adminUsername: j['admin_username'] as String?,
        adminNames: j['admin_names'] as String?,
        adminsCount: _int(j['admins_count']),
        places: _int(j['places']),
        people: _int(j['people']),
        servants: _int(j['servants']),
        campaigns: _int(j['campaigns']),
        visits: _int(j['visits']),
        sections: ((j['sections_detail'] as List?) ?? const [])
            .map((e) => SectionStats.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}

class OwnerOverview {
  OwnerOverview({
    this.branches = 0,
    this.admins = 0,
    this.servants = 0,
    this.places = 0,
    this.people = 0,
    this.campaigns = 0,
    this.visits = 0,
  });

  final int branches;
  final int admins;
  final int servants;
  final int places;
  final int people;
  final int campaigns;
  final int visits;

  factory OwnerOverview.fromJson(Map<String, dynamic> j) => OwnerOverview(
        branches: _int(j['branches']),
        admins: _int(j['admins']),
        servants: _int(j['servants']),
        places: _int(j['places']),
        people: _int(j['people']),
        campaigns: _int(j['campaigns']),
        visits: _int(j['visits']),
      );
}

/// صف في شاشة الخدام/الحسابات عند الأمين
class ServantRow {
  ServantRow({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    this.phone,
    this.active = true,
    this.mustChange = false,
    this.assignments = 0,
    this.section,
    this.college,
    this.studyYear,
    this.country,
    this.fatherOfConfession,
    this.birthDate,
  });

  final String id;
  final String name;
  final String username;
  final String role;
  final String? phone;
  final bool active;
  final bool mustChange;
  final int assignments;
  final String? section;
  final String? college;
  final String? studyYear;
  final String? country;
  final String? fatherOfConfession;
  final String? birthDate;

  String get sectionLabel => section == 'girls' ? 'بنات' : (section == 'boys' ? 'أولاد' : '');

  String get roleLabel {
    switch (role) {
      case 'branch_admin':
        return 'أمين فرع';
      case 'service_admin':
        return 'أمين خدمة';
      case 'priest':
        return 'كاهن';
      default:
        return 'خادم';
    }
  }

  factory ServantRow.fromJson(Map<String, dynamic> j) => ServantRow(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        username: '${j['username'] ?? ''}',
        role: '${j['role'] ?? 'servant'}',
        phone: j['phone'] as String?,
        active: j['is_active'] != false,
        mustChange: j['must_change_password'] == true,
        section: j['section'] as String?,
        college: j['college'] as String?,
        studyYear: j['study_year'] as String?,
        country: j['country'] as String?,
        fatherOfConfession: j['father_of_confession'] as String?,
        birthDate: (j['birth_date'] as String?)?.split('T').first,
        assignments: _int(j['assignments']),
      );
}

/// افتقاد زي ما شاشة الأمين بتشوفها (كل افتقادات الفرع)
class AdminCampaign {
  AdminCampaign({
    required this.id,
    required this.name,
    required this.startsOn,
    required this.endsOn,
    this.status = 'open',
    this.branchName,
    this.placesTotal = 0,
    this.placesDone = 0,
    this.servantsCount = 0,
  });

  final String id;
  final String name;
  final String startsOn;
  final String endsOn;
  final String status;
  final String? branchName;
  final int placesTotal;
  final int placesDone;
  final int servantsCount;

  bool get closed => status == 'closed';
  int get percent => placesTotal == 0 ? 0 : ((placesDone * 100) / placesTotal).round();

  factory AdminCampaign.fromJson(Map<String, dynamic> j) => AdminCampaign(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        startsOn: '${j['starts_on'] ?? ''}'.split('T').first,
        endsOn: '${j['ends_on'] ?? ''}'.split('T').first,
        status: '${j['status'] ?? 'open'}',
        branchName: j['branch_name'] as String?,
        placesTotal: _int(j['places_total']),
        placesDone: _int(j['places_done']),
        servantsCount: _int(j['servants_count']),
      );
}

/// مكان في شاشة الأماكن عند الأمين
class AdminPlace {
  AdminPlace({
    required this.id,
    required this.address,
    this.floor,
    this.apartmentNo,
    this.people = 0,
    this.hasLocation = false,
    this.servants = const [],
    this.section,
  });

  final String id;
  final String address;
  final String? section;

  String get sectionLabel => section == 'girls' ? 'بنات' : (section == 'boys' ? 'أولاد' : '');
  final String? floor;
  final String? apartmentNo;
  final int people;
  final bool hasLocation;
  final List<AdminPlaceServant> servants;

  factory AdminPlace.fromJson(Map<String, dynamic> j) => AdminPlace(
        id: '${j['id']}',
        address: '${j['address'] ?? ''}',
        section: j['section'] as String?,
        floor: j['floor'] as String?,
        apartmentNo: j['apartment_no'] as String?,
        people: _int(j['people']),
        hasLocation: j['lat'] != null && j['lon'] != null,
        servants: ((j['servants'] as List?) ?? const [])
            .map((e) => AdminPlaceServant.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}

/// مسؤول المكان في الإسناد السنوي
class AdminPlaceServant {
  AdminPlaceServant({required this.id, required this.name});
  final String id;
  final String name;

  factory AdminPlaceServant.fromJson(Map<String, dynamic> j) =>
      AdminPlaceServant(id: '${j['id']}', name: '${j['name'] ?? ''}');
}
