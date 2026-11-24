import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/domain/services/journal_reminders.dart';
import 'package:memoria_flutter/domain/services/review_prompt.dart';
import 'package:memoria_flutter/presentation/controllers/home/home_deck_reminders_controller.dart';
import 'package:memoria_flutter/presentation/controllers/home/home_deck_review_controller.dart';

void main() {
  group('HomeDeckRemindersController', () {
    test('periyot, akış, gizlilik ve izin davranışı korunur', () {
      fakeAsync((FakeAsync async) {
        final StreamController<ReminderNavigation> opened =
            StreamController<ReminderNavigation>.broadcast();
        const ReminderNavigation pending = ReminderNavigation(
          '2026-11-24',
          'entry-1',
        );
        int configures = 0;
        int permissions = 0;
        int privacyCalls = 0;
        int navigations = 0;
        bool journalReady = true;
        bool canConsume = true;

        final HomeDeckRemindersController controller =
            HomeDeckRemindersController(
              opened: opened.stream,
              configure:
                  (JournalEntries entries, String language, bool redact) async {
                    configures++;
                    expect(language, 'tr');
                    expect(redact, privacyCalls > 0);
                  },
              takePending: () => pending,
              requestPermissionAfterSave: () async {
                permissions++;
                return true;
              },
              setPrivacy: (bool redact) async {
                privacyCalls++;
              },
              entries: () => const <String, List<JournalEntry>>{},
              language: () => 'tr',
              isRedacted: () => privacyCalls > 0,
              isActive: () => true,
              isJournalReady: () => journalReady,
              canConsume: () => canConsume,
              onNavigate: (ReminderNavigation event) {
                navigations++;
                expect(event, pending);
              },
            );

        controller.attach();
        async.elapse(const Duration(minutes: 1));
        expect(configures, 1);

        opened.add(pending);
        async.flushMicrotasks();
        expect(navigations, 1);

        journalReady = false;
        controller.refresh();
        expect(configures, 1);
        journalReady = true;

        canConsume = false;
        opened.add(pending);
        async.flushMicrotasks();
        expect(navigations, 1);
        canConsume = true;

        controller.handlePrivacyChange(true);
        async.flushMicrotasks();
        expect(privacyCalls, 1);
        expect(configures, 2);
        expect(navigations, 2);

        expect(
          awaitResult(controller.requestPermissionAfterSave(), async),
          isTrue,
        );
        expect(permissions, 1);

        controller.dispose();
        async.elapse(const Duration(minutes: 2));
        expect(configures, 2);

        opened.close();
      });
    });
  });

  group('HomeDeckReviewController', () {
    test('5. yeni notta 1200 ms sonra modal gösterilir', () {
      fakeAsync((FakeAsync async) {
        final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
        int shown = 0;
        final HomeDeckReviewController controller = HomeDeckReviewController(
          prefs: prefs,
          isActive: () => true,
          isBlocked: () => false,
          language: () => 'tr',
          tokens: () => AppThemes.midnight,
          showModal: (strings, tokens, store) async {
            shown++;
            expect(strings.language, 'tr');
            expect(tokens, AppThemes.midnight);
            expect(store, same(prefs));
          },
        );

        for (int i = 0; i < ReviewPrompt.targetNoteCount; i++) {
          unawaited(controller.recordNoteAndMaybeReview());
          async.flushMicrotasks();
        }
        expect(controller.hasScheduledPrompt, isTrue);
        expect(shown, 0);

        async.elapse(HomeDeckReviewController.promptDelay);
        expect(shown, 1);
        controller.dispose();
      });
    });

    test('izin verilmezse veya etkileşim bloğuysa modal açılmaz', () {
      fakeAsync((FakeAsync async) {
        final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
        int shown = 0;
        bool blocked = true;
        final HomeDeckReviewController controller = HomeDeckReviewController(
          prefs: prefs,
          isActive: () => true,
          isBlocked: () => blocked,
          language: () => 'tr',
          tokens: () => AppThemes.midnight,
          showModal: (_, _, _) async {
            shown++;
          },
        );

        for (int i = 0; i < ReviewPrompt.targetNoteCount; i++) {
          unawaited(controller.recordNoteAndMaybeReview(allowPrompt: false));
          async.flushMicrotasks();
        }
        expect(controller.hasScheduledPrompt, isFalse);

        // Blok kalkmadan önce tetiklenen istek zaman aşımında iptal edilir.
        unawaited(controller.recordNoteAndMaybeReview());
        async.flushMicrotasks();
        async.elapse(HomeDeckReviewController.promptDelay);
        expect(shown, 0);
        expect(blocked, isTrue);
        controller.dispose();
      });
    });
  });
}

/// `fakeAsync` içinde kısa bir Future sonucunu senkron okumak için yardımcı.
T awaitResult<T>(Future<T> future, FakeAsync async) {
  late T value;
  future.then((T result) => value = result);
  async.flushMicrotasks();
  return value;
}
