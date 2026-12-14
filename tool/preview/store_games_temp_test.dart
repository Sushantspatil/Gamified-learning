import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillverse_app/app/theme/app_spacing.dart';
import 'package:skillverse_app/features/questions/domain/entities/question.dart';
import 'package:skillverse_app/features/quiz/domain/entities/match_the_following_models.dart';
import 'package:skillverse_app/features/quiz/domain/entities/sort_it_out_models.dart';
import 'package:skillverse_app/features/quiz/presentation/widgets/match_the_following_view.dart';
import 'package:skillverse_app/features/quiz/presentation/widgets/mcq_question_view.dart';
import 'package:skillverse_app/features/quiz/presentation/widgets/sort_it_right_view.dart';
import 'package:skillverse_app/features/quiz/presentation/widgets/sudden_death_question_view.dart';
import 'package:skillverse_app/shared/widgets/game_scaffold.dart';

import 'store_support_temp.dart';

const coins = 1240;
Widget screen(Widget view) => GameScaffold(body: SafeArea(child: view));

const m = MatchBoard(
  questionCode: 'mm-02-match-01',
  prompt: 'Match each product to its answer',
  leftItems: [
    MatchPairItem(id: 'a', text: '8 × 7'),
    MatchPairItem(id: 'b', text: '9 × 4'),
    MatchPairItem(id: 'c', text: '6 × 8'),
    MatchPairItem(id: 'd', text: '7 × 9'),
  ],
  rightItems: [
    MatchPairItem(id: '36', text: '36'),
    MatchPairItem(id: '56', text: '56'),
    MatchPairItem(id: '63', text: '63'),
    MatchPairItem(id: '48', text: '48'),
  ],
  solutionMap: {'a': '56', 'b': '36', 'c': '48', 'd': '63'},
);

const items = {
  'Bills Receivable': 'a',
  'Bank Overdraft': 'b',
  'Cash at Bank': 'a',
  'Bank Loan': 'b',
  'Furniture and Fixtures': 'a',
  'Bills Payable': 'b',
  'Investments': 'a',
  'Sundry Debtors': 'a',
  'Income Received in Advance': 'b',
  'Plant and Machinery': 'a',
};
final cards = [
  for (final e in items.entries)
    SortItOutCard(
      id: e.key,
      prompt: e.key,
      points: 3,
      correctOption: e.value,
      options: const [
        QuestionOption(id: 'a', text: 'Assets'),
        QuestionOption(id: 'b', text: 'Liabilities'),
      ],
    ),
];

Future<void> advance(WidgetTester tester, int ms) async {
  for (int i = 0; i < ms; i += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(initCapture);

  for (final short in [false, true]) {
    testWidgets(short ? 'mcq short' : 'mcq', (tester) async {
      final q = short
          ? const McqQuestion(
              id: 'acc1',
              topicId: 'accounting',
              points: 3,
              prompt: 'Which item is an asset?',
              options: [
                QuestionOption(id: 'a', text: 'Revenue'),
                QuestionOption(id: 'b', text: 'Inventory'),
                QuestionOption(id: 'c', text: 'Expense'),
                QuestionOption(id: 'd', text: 'Capital'),
              ],
              correctOptionId: 'b',
              hint: 'Think about items a business owns or can sell.',
            )
          : const McqQuestion(
              id: 'acc2',
              topicId: 'accounting',
              points: 3,
              prompt: 'What is another commonly used name for a Pay-in-slip?',
              options: [
                QuestionOption(id: 'a', text: 'Withdrawal slip'),
                QuestionOption(id: 'b', text: 'Deposit slip'),
                QuestionOption(id: 'c', text: 'Credit note'),
                QuestionOption(id: 'd', text: 'Bank advice'),
              ],
              correctOptionId: 'b',
            );
      await mount(
        tester,
        screen(
          Padding(
            padding: AppSpacing.paddingMd,
            child: McqQuestionView(
              question: q,
              currentIndex: 5,
              totalQuestions: 10,
              currentStreak: 5,
              coins: coins,
              energy: 0,
              onExit: () {},
              onSubmit: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.text(q.options[1].text));
      await tester.pump();
      await advance(tester, 500);
      await snap(tester, short ? 'mcq-short' : 'mcq');
    });
  }

  testWidgets('match', (tester) async {
    await mount(
      tester,
      screen(
        MatchTheFollowingView(
          board: m,
          coinBalanceOverride: coins,
          currentIndex: 2,
          totalQuestions: 5,
          confirmedMatches: const {'a': '56', 'b': '36'},
          selectedLeftId: 'c',
          onLeftTap: (_) {},
          onRightTap: (_) {},
          onBoardSubmit: (_, __) {},
          onExit: () {},
        ),
      ),
    );
    await snap(tester, 'match');
  });

  testWidgets('sudden', (tester) async {
    await mount(
      tester,
      screen(
        SuddenDeathQuestionView(
          question: const SuddenDeathQuestion(
            id: 'mm-03-sd-0063',
            topicId: 'mental-maths-hard',
            points: 3,
            prompt: '72 ÷ 8 = ?',
            options: [
              QuestionOption(id: 'a', text: '9'),
              QuestionOption(id: 'b', text: '10'),
            ],
            correctOptionId: 'a',
          ),
          currentIndex: 6,
          totalQuestions: 10,
          currentStreak: 6,
          bestStreak: 9,
          remainingTimeMs: 9000,
          coins: coins,
          energy: 0,
          onExit: () {},
          onSkip: () {},
          onAddTime: () {},
          onSelectOption: (_) {},
          onTimeout: () {},
        ),
      ),
    );
    await snap(tester, 'sudden');
    await advance(tester, 4000);
    await snap(tester, 'sudden-rush');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sort', (tester) async {
    await mount(
      tester,
      screen(
        SortItRightView(
          cards: cards,
          currentIndex: 0,
          totalQuestions: cards.length,
          currentStreak: 0,
          coins: coins,
          energy: 0,
          onExit: () {},
          onOptionSubmitted: (_) {},
          onTimeout: () {},
        ),
      ),
    );
    for (final side in ['Assets', 'Liabilities', 'Assets']) {
      await tester.tap(find.text(side).first);
      await tester.pump();
      await advance(tester, 1150);
    }
    await snap(tester, 'sort');
    await advance(tester, 1100);
    await snap(tester, 'sort-fall');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
