import 'package:cloud_firestore/cloud_firestore.dart';

typedef Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

String _str(Object? v) => v is String ? v : '';
String? _strOrNull(Object? v) => v is String && v.isNotEmpty ? v : null;
DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

const issueStatuses = {'open': 'Open', 'in_progress': 'In progress', 'resolved': 'Resolved'};
const taskStatuses = {'todo': 'To do', 'doing': 'Doing', 'done': 'Done'};

class Member {
  Member({required this.id, required this.name, required this.email, required this.phone, this.createdAt});
  final String id;
  final String name;
  final String email;
  final String phone;
  final DateTime? createdAt;

  factory Member.fromMap(String id, Map<String, dynamic> m) => Member(
        id: id,
        name: _str(m['name']),
        email: _str(m['email']),
        phone: _str(m['phone']),
        createdAt: _time(m['createdAt']),
      );
  factory Member.fromDoc(Doc d) => Member.fromMap(d.id, d.data());
}

class Issue {
  Issue({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.ownerId,
    this.dueDate,
    this.createdAt,
  });
  final String id;
  final String title;
  final String description;
  final String status;
  final String ownerId;
  final String? dueDate;
  final DateTime? createdAt;

  factory Issue.fromDoc(Doc d) {
    final m = d.data();
    return Issue(
      id: d.id,
      title: _str(m['title']),
      description: _str(m['description']),
      status: _str(m['status']),
      ownerId: _str(m['ownerId']),
      dueDate: _strOrNull(m['dueDate']),
      createdAt: _time(m['createdAt']),
    );
  }
  String get statusLabel => issueStatuses[status] ?? status;
}

class Task {
  Task({
    required this.id,
    required this.issueId,
    required this.title,
    required this.description,
    required this.status,
    required this.createdBy,
    this.assigneeId,
    this.dueDate,
  });
  final String id;
  final String issueId;
  final String title;
  final String description;
  final String status;
  final String createdBy;
  final String? assigneeId;
  final String? dueDate;

  factory Task.fromDoc(Doc d) {
    final m = d.data();
    return Task(
      id: d.id,
      issueId: _str(m['issueId']),
      title: _str(m['title']),
      description: _str(m['description']),
      status: _str(m['status']),
      createdBy: _str(m['createdBy']),
      assigneeId: _strOrNull(m['assigneeId']),
      dueDate: _strOrNull(m['dueDate']),
    );
  }
  String get statusLabel => taskStatuses[status] ?? status;
}

class Comment {
  Comment({required this.id, required this.authorId, required this.text, this.createdAt});
  final String id;
  final String authorId;
  final String text;
  final DateTime? createdAt;

  factory Comment.fromDoc(Doc d) {
    final m = d.data();
    return Comment(id: d.id, authorId: _str(m['authorId']), text: _str(m['text']), createdAt: _time(m['createdAt']));
  }
}

/// How well an issue's tasks are covered. Same labels as the website.
class Health {
  Health(this.label, this.total, this.unassigned);
  final String label;
  final int total;
  final int unassigned;
  int get assigned => total - unassigned;

  String get sentence {
    if (label == 'Orphaned') return 'No tasks yet. Add the first one.';
    if (label == 'Covered') return 'Every task has someone.';
    final left = '$unassigned still ${unassigned == 1 ? 'needs' : 'need'} a person.';
    if (label == 'At risk') return 'Most tasks need someone. $left';
    return '${unassigned * 2 == total ? 'Half the' : 'Most'} tasks have someone. $left';
  }
}

Health issueHealth(List<Task> tasks) {
  final total = tasks.length;
  final unassigned = tasks.where((t) => t.assigneeId == null).length;
  String label;
  if (total == 0) {
    label = 'Orphaned';
  } else if (unassigned == 0) {
    label = 'Covered';
  } else if (unassigned > total / 2) {
    label = 'At risk';
  } else {
    label = 'Thin';
  }
  return Health(label, total, unassigned);
}

/// Soonest due date first; tasks without one go last.
int bySoonestDue(Task a, Task b) {
  if (a.dueDate == b.dueDate) return a.title.compareTo(b.title);
  if (a.dueDate == null) return 1;
  if (b.dueDate == null) return -1;
  return a.dueDate!.compareTo(b.dueDate!);
}
