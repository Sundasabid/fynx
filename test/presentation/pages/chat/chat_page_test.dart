// What the chat screen shows in each of its states: a cold start, a failed
// read, no chats at all, a conversation being opened, a reply in flight.
// Also the two things it used to get wrong without saying so — a Send button
// that was live on an empty field, and a Rename that did nothing when the
// name was blank (audit H8, M9, M12).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/widgets/feedback/screen_state_views.dart';
import 'package:penny/domain/entities/chat_message.dart';
import 'package:penny/domain/entities/chat_session.dart';
import 'package:penny/presentation/bloc/chat/chat_bloc.dart';
import 'package:penny/presentation/bloc/chat/chat_event.dart';
import 'package:penny/presentation/bloc/chat/chat_state.dart';
import 'package:penny/presentation/pages/chat/chat_page.dart';
import 'package:penny/presentation/pages/chat/widgets/chat_bubble.dart';
import 'package:penny/presentation/pages/chat/widgets/session_card.dart';
import 'package:penny/presentation/pages/chat/widgets/thinking_bubble.dart';

import '../../../support/pump_screen.dart';

class _ChatBloc extends MockBloc<ChatEvent, ChatState> implements ChatBloc {}

ChatSession _session({
  String id = 's1',
  String title = 'Saving for a laptop',
  bool isPinned = false,
  int day = 3,
}) => ChatSession(
  id: id,
  title: title,
  messages: const [],
  updatedAt: DateTime.utc(2026, 1, day),
  isPinned: isPinned,
);

ChatMessage _ask(String text, {int second = 1}) => ChatMessage(
  text: text,
  role: MessageRole.user,
  timestamp: DateTime.utc(2026, 1, 3, 12, 0, second),
);

ChatMessage _reply(String text, {int second = 2}) => ChatMessage(
  text: text,
  role: MessageRole.model,
  timestamp: DateTime.utc(2026, 1, 3, 12, 0, second),
);

/// An assistant reply goes through Markdown, which builds a RichText and not
/// a Text, so `find.text` cannot see it.
Finder _replyText(String text) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText().contains(text),
  description: 'a reply containing "$text"',
);

/// Lets one frame's work finish without waiting for the screen to go still.
///
/// The thinking dots pulse on an endless `repeat`, so pumpAndSettle never
/// returns while a reply is in flight — it times out after ten minutes.
Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 400));

Future<_ChatBloc> _pump(
  WidgetTester tester,
  ChatState state, {
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
}) async {
  final chat = _ChatBloc();
  whenListen(chat, const Stream<ChatState>.empty(), initialState: state);
  addTearDown(chat.close);

  await pumpScreen(
    tester,
    const ChatPage(),
    brightness: brightness,
    textScale: textScale,
    size: size,
    // Above the Navigator, as main.dart has it: the confirm sheet is a route
    // of its own and reads the bloc from its own context.
    aboveNavigator: (app) =>
        BlocProvider<ChatBloc>.value(value: chat, child: app),
  );
  return chat;
}

ChatState _sessionsState({
  List<ChatSession> sessions = const [],
  bool isLoading = false,
  Failure? failure,
  String? cursor,
}) => ChatState(
  messages: const [],
  sessions: sessions,
  isLoading: isLoading,
  failure: failure,
  sessionsCursor: cursor,
);

ChatState _openState({
  List<ChatMessage> messages = const [],
  bool isLoading = false,
  Failure? failure,
  String? messagesCursor,
  bool isLoadingMore = false,
  String title = 'Saving for a laptop',
}) => ChatState(
  messages: messages,
  sessions: [_session(title: title)],
  isLoading: isLoading,
  currentSessionId: 's1',
  failure: failure,
  messagesCursor: messagesCursor,
  isLoadingMore: isLoadingMore,
);

void main() {
  setUpAll(() {
    registerFallbackValue(LoadSessionsRequested());
  });

  group('the chat list', () {
    testWidgets('a cold start shows a labelled spinner, not "no chats yet"', (
      tester,
    ) async {
      await _pump(tester, _sessionsState(isLoading: true));

      expect(find.byType(AppLoadingView), findsOneWidget);
      expect(find.text('No chats yet'), findsNothing);
      expect(
        tester.widget<AppLoadingView>(find.byType(AppLoadingView)).label,
        'Loading your chats',
      );
      expectNoOverflow(tester);
    });

    testWidgets('a failed read is the screen, not an empty list', (
      tester,
    ) async {
      final chat = await _pump(
        tester,
        _sessionsState(
          failure: const NetworkFailure(debugDetail: 'SocketException: 111'),
        ),
      );

      expect(find.byType(AppErrorView), findsOneWidget);
      expect(
        find.text('No internet connection. Please try again.'),
        findsOneWidget,
      );
      // Nothing of the developer's half reaches the screen (audit H2).
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.text('No chats yet'), findsNothing);

      clearInteractions(chat);
      await tester.tap(find.text('Retry'));
      await _settle(tester);
      verify(() => chat.add(any(that: isA<LoadSessionsRequested>()))).called(1);
    });

    testWidgets('no chats offers to start the first one', (tester) async {
      final chat = await _pump(tester, _sessionsState());

      expect(find.text('No chats yet'), findsOneWidget);
      clearInteractions(chat);
      await tester.tap(find.text('Start first chat'));
      await _settle(tester);
      verify(
        () => chat.add(any(that: isA<CreateNewSessionRequested>())),
      ).called(1);
      expectNoOverflow(tester);
    });

    testWidgets('a page of chats lists them, pinned ones said once', (
      tester,
    ) async {
      await _pump(
        tester,
        _sessionsState(
          sessions: [
            _session(id: 's1', title: 'Saving for a laptop', isPinned: true),
            _session(id: 's2', title: 'Rent review', day: 2),
          ],
        ),
      );

      expect(find.byType(SessionCard), findsNWidgets(2));
      expect(find.text('Pinned • 3 Jan'), findsOneWidget);
      expect(find.text('2 Jan'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('tapping a chat opens it', (tester) async {
      final chat = await _pump(tester, _sessionsState(sessions: [_session()]));

      clearInteractions(chat);
      await tester.tap(find.text('Saving for a laptop'));
      await _settle(tester);
      verify(() => chat.add(const SelectSessionRequested('s1'))).called(1);
    });
  });

  group('paging the chat list', () {
    testWidgets('the row past the last chat asks for the next page', (
      tester,
    ) async {
      final chat = await _pump(
        tester,
        _sessionsState(sessions: [_session()], cursor: 'after-s1'),
      );

      // Asked for after the frame, never from inside the builder: a build
      // that adds an event is a side effect in build, and the framework
      // throws for it.
      await _settle(tester);
      expect(tester.takeException(), isNull);
      verify(
        () => chat.add(any(that: isA<LoadMoreSessionsRequested>())),
      ).called(greaterThanOrEqualTo(1));
    });

    testWidgets('the last page has no loader row', (tester) async {
      await _pump(tester, _sessionsState(sessions: [_session()]));

      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('an open conversation', () {
    testWidgets('opening one shows a labelled loader, not a blank chat', (
      tester,
    ) async {
      await _pump(tester, _openState(isLoading: true));

      expect(find.byType(AppLoadingView), findsOneWidget);
      expect(
        tester.widget<AppLoadingView>(find.byType(AppLoadingView)).label,
        'Opening this conversation',
      );
      expect(find.text("Hello! I'm Fynx AI."), findsNothing);
      expectNoOverflow(tester);
    });

    testWidgets('an empty one shows the intro and the openers', (tester) async {
      await _pump(tester, _openState());

      expect(find.text("Hello! I'm Fynx AI."), findsOneWidget);
      expect(find.text('Analyze my spending'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('its own name is in the app bar', (tester) async {
      await _pump(tester, _openState(title: 'Rent review'));

      expect(find.text('Rent review'), findsOneWidget);
      expect(find.text('Fynx AI Advisor'), findsNothing);
    });

    testWidgets('messages are shown, and the openers are not', (tester) async {
      await _pump(
        tester,
        _openState(
          messages: [_ask('What did I spend on food?'), _reply('About 4,000.')],
        ),
      );
      await _settle(tester);

      expect(find.text('What did I spend on food?'), findsOneWidget);
      expect(_replyText('About 4,000.'), findsOneWidget);
      expect(find.byType(ChatBubble), findsNWidgets(2));
      expect(find.text('Analyze my spending'), findsNothing);
      expectNoOverflow(tester);
    });

    testWidgets('a reply in flight is announced, not just drawn', (
      tester,
    ) async {
      await _pump(
        tester,
        _openState(
          messages: [_ask('What did I spend on food?')],
          isLoading: true,
        ),
      );
      await _settle(tester);

      expect(find.byType(ThinkingBubble), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(ThinkingBubble)).label,
        contains('thinking'),
      );
    });

    testWidgets('earlier messages are asked for, not scrolled away from', (
      tester,
    ) async {
      final chat = await _pump(
        tester,
        _openState(
          messages: [_ask('What did I spend on food?')],
          messagesCursor: 'before-1',
        ),
      );
      await _settle(tester);

      clearInteractions(chat);
      await tester.tap(find.text('Load earlier messages'));
      await _settle(tester);
      verify(
        () => chat.add(any(that: isA<LoadOlderMessagesRequested>())),
      ).called(1);
    });

    testWidgets('back leaves the conversation before it leaves the screen', (
      tester,
    ) async {
      final chat = await _pump(tester, _openState());

      clearInteractions(chat);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await _settle(tester);
      verify(
        () => chat.add(any(that: isA<DeselectSessionRequested>())),
      ).called(1);
    });
  });

  group('sending a question', () {
    testWidgets('Send is dead until something is typed', (tester) async {
      final chat = await _pump(tester, _openState());

      final send = find.widgetWithIcon(IconButton, Icons.send_rounded);
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'How much is left?');
      await tester.pump();
      expect(tester.widget<IconButton>(send).onPressed, isNotNull);

      clearInteractions(chat);
      await tester.tap(send);
      await _settle(tester);

      final sent =
          verify(
                () => chat.add(captureAny(that: isA<SendMessageRequested>())),
              ).captured.single
              as SendMessageRequested;
      expect(sent.message, 'How much is left?');
      // The field is cleared, so the question cannot be sent twice.
      expect(find.text('How much is left?'), findsNothing);
    });

    testWidgets('Send is held while a reply is in flight', (tester) async {
      await _pump(
        tester,
        _openState(
          messages: [_ask('What did I spend on food?')],
          isLoading: true,
        ),
      );
      await _settle(tester);

      await tester.enterText(find.byType(TextField), 'And on rent?');
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.send_rounded),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('an opener sends its own question', (tester) async {
      final chat = await _pump(tester, _openState());

      clearInteractions(chat);
      // The first one: the test font draws every glyph as a square, so the
      // later chips sit well off a 390pt screen here and nowhere near it on
      // a real phone.
      await tester.tap(find.text('Analyze my spending'));
      await _settle(tester);

      final sent =
          verify(
                () => chat.add(captureAny(that: isA<SendMessageRequested>())),
              ).captured.single
              as SendMessageRequested;
      expect(sent.message, 'Analyze my spending');
    });

    testWidgets('whitespace alone is not a question', (tester) async {
      final chat = await _pump(tester, _openState());

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.send_rounded),
            )
            .onPressed,
        isNull,
      );
      verifyNever(() => chat.add(any(that: isA<SendMessageRequested>())));
    });
  });

  group('renaming and deleting', () {
    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
    }

    testWidgets('a blank name says so instead of doing nothing', (
      tester,
    ) async {
      final chat = await _pump(tester, _sessionsState(sessions: [_session()]));
      await openMenu(tester);
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '   ');
      clearInteractions(chat);
      await tester.tap(find.widgetWithText(TextButton, 'Rename'));
      await tester.pumpAndSettle();

      expect(find.text('A chat name is required.'), findsOneWidget);
      // Still open, and the bloc was never told anything.
      expect(find.text('Rename chat'), findsOneWidget);
      verifyNever(
        () => chat.add(any(that: isA<UpdateSessionTitleRequested>())),
      );
    });

    testWidgets('a new name reaches the bloc trimmed', (tester) async {
      final chat = await _pump(tester, _sessionsState(sessions: [_session()]));
      await openMenu(tester);
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '  Laptop fund  ');
      clearInteractions(chat);
      await tester.tap(find.widgetWithText(TextButton, 'Rename'));
      await tester.pumpAndSettle();

      verify(
        () => chat.add(
          const UpdateSessionTitleRequested(
            sessionId: 's1',
            title: 'Laptop fund',
          ),
        ),
      ).called(1);
    });

    testWidgets('deleting asks first, and names the chat', (tester) async {
      final chat = await _pump(tester, _sessionsState(sessions: [_session()]));
      await openMenu(tester);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Saving for a laptop'), findsWidgets);
      clearInteractions(chat);

      // Backing out changes nothing.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => chat.add(any(that: isA<DeleteSessionRequested>())));

      await openMenu(tester);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      verify(() => chat.add(const DeleteSessionRequested('s1'))).called(1);
    });
  });

  group('a failure over a list already on screen', () {
    testWidgets('is a toast, and says nothing a developer wrote', (
      tester,
    ) async {
      final chat = _ChatBloc();
      final start = _sessionsState(sessions: [_session()]);
      whenListen(
        chat,
        Stream<ChatState>.fromIterable([
          start.copyWith(
            failure: const ServerFailure(
              message: 'Fynx could not reach the assistant.',
              debugDetail: 'PostgresException(42P01)',
            ),
          ),
        ]),
        initialState: start,
      );
      addTearDown(chat.close);

      await pumpScreen(
        tester,
        const ChatPage(),
        aboveNavigator: (app) =>
            BlocProvider<ChatBloc>.value(value: chat, child: app),
      );
      await _settle(tester);

      expect(find.text('Fynx could not reach the assistant.'), findsOneWidget);
      expect(find.textContaining('PostgresException'), findsNothing);
      // The list is still there: a toast, not a replaced screen.
      expect(find.byType(SessionCard), findsOneWidget);
      expect(find.byType(AppErrorView), findsNothing);
    });
  });

  group('a large system font on a small phone', () {
    testWidgets('the chat list does not overflow', (tester) async {
      await _pump(
        tester,
        _sessionsState(
          sessions: [
            _session(title: 'Saving for a laptop by the end of March'),
            _session(id: 's2', title: 'Rent review', isPinned: true, day: 2),
          ],
        ),
        textScale: 2.0,
        size: smallPhone,
      );

      expectNoOverflow(tester);
    });

    testWidgets('an open conversation does not overflow', (tester) async {
      await _pump(
        tester,
        _openState(
          messages: [
            _ask('What did I spend on food last month and the month before?'),
            _reply('About 4,000 rupees, which is up a fifth on November.'),
          ],
        ),
        textScale: 2.0,
        size: smallPhone,
      );
      await _settle(tester);

      expectNoOverflow(tester);
    });

    testWidgets('the openers do not overflow in light mode', (tester) async {
      await _pump(
        tester,
        _openState(),
        brightness: Brightness.light,
        textScale: 2.0,
        size: smallPhone,
      );

      expectNoOverflow(tester);
    });
  });
}
