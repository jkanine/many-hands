import 'package:flutter_test/flutter_test.dart';
import 'package:many_hands/models.dart';
import 'package:many_hands/util.dart';
import 'package:many_hands/voice.dart';
import 'package:many_hands/chat_repo.dart';

Task _t(String id, String? who) => Task(id: id, issueId: 'i', title: id, description: '', status: 'todo', createdBy: 'x', assigneeId: who);

void main() {
  test('phone numbers format the way the database rules expect', () {
    expect(formatPhone('5551234567'), '(555) 123-4567');
    expect(formatPhone('1 (555) 123'), '(555) 123');
    expect(phoneDigits('+1 555-123-4567'), '5551234567');
  });

  test('issue health labels match the website', () {
    expect(issueHealth([]).label, 'Orphaned');
    expect(issueHealth([_t('a', 'u'), _t('b', 'u')]).label, 'Covered');
    expect(issueHealth([_t('a', 'u'), _t('b', null)]).label, 'Thin');
    expect(issueHealth([_t('a', 'u'), _t('b', null), _t('c', null)]).label, 'At risk');
  });

  test('speech is inserted at the cursor with spaces and respects the length limit', () {
    expect(insertSpeech('Fix the', 7, 7, 'roof').text, 'Fix the roof');
    expect(insertSpeech('Fix the old roof', 8, 11, 'new').text, 'Fix the new roof');
    expect(insertSpeech('Hi', 2, 2, 'there my friend', maxLength: 10).text, 'Hi there m');
  });

  test('conversation ids match the website', () {
    expect(conversationIdFor('b', 'a'), 'a~b');
    expect(() => conversationIdFor('a', 'a'), throwsA(anything));
  });
}
