# Backend API inventory

Which server routes the app uses, which it does not, and which features still have no server behind them. Checked against the code of both repositories on 2026-12-26.

Update this file whenever a route or `lib/core/network/api_endpoints.dart` changes.

## Basics

- **Server:** `GamifiedQuizApp_digitalHQ` (Go) on Zoho Catalyst AppSail. The default address is in `lib/core/network/api_config.dart`; for a local server pass `--dart-define=BASE_URL=http://localhost:8080/api/v1` (from the Android emulator, `http://10.0.2.2:8080/api/v1`).
- **Paths** below are relative to `/api/v1`. The server also answers the same paths without that prefix.
- **Login:** every route the app uses needs `Authorization: Bearer <accessToken>`, except log in, sign up, Google sign-in and token refresh. `ApiClient` adds the token, refreshes it once after a 401 and repeats the request.
- **Responses** are `{success, message, data, errors, timestamp}`. `ApiClient` returns `data` and throws a typed exception for errors.

## 1. Routes the app uses

| Feature | Routes | App code (`lib/features/`) |
|---|---|---|
| Log in, sign up, Google sign-in | `POST /auth/login`, `/auth/signup`, `/auth/google` | `authentication` |
| Session, token refresh, log out | `GET /session`, `POST /auth/refresh`, `POST /auth/logout` | `authentication`, `core/network/api_client.dart` |
| Profile | `GET /profile`, `PUT /profile`, `POST /profile/setup` | `profile`, `authentication` |
| Subjects, chapters, question counts | `GET /subjects` | `learning_paths`, `chapters` |
| Start or leave a game (all four modes) | `POST /quiz/sessions/create`, `/quiz/sessions/abandon` | `quiz` |
| MCQ | `POST /quiz/sessions/complete`, `/quiz/power-ups/fifty-fifty` | `quiz` |
| Match the Following | `POST /quiz/match-the-following/complete` | `quiz` |
| Sort It Out | `POST /quiz/sort-it-out/complete` | `quiz` |
| Sudden Death | `POST /quiz/sudden-death/question`, `/answer`, `/power-up` | `quiz` |
| Leaderboard (Global only) | `GET /leaderboard` | `leaderboard` |
| Coins and gems | `GET /wallet/balance`, `GET /wallet/transactions`, `POST /wallet/debit`, `POST /wallet/credit` | `wallet`, `rewards` |
| Daily goals | `GET /daily-goals`, `POST /daily-goals/claim` | `daily_missions` |
| Streak rewards | `GET /streak`, `POST /streak/claim`, `/streak/freeze` | `streaks` |
| Google Play purchases | `GET /billing/products`, `/billing/account-id`, `/billing/entitlements`, `POST /billing/verify`, `POST /pass/monthly-gems` | `monetization` |
| Rewarded ads | `GET /ads/config`, `POST /ads/rewards`, `GET /ads/rewards/:id` (`/dev-complete` on development servers) | `monetization` |
| Power-up tokens held | `GET /power-ups` | `monetization` |
| Usage analytics | `POST /analytics/events` | `analytics` |

An MCQ game is graded on the phone and sent once, at the end, with `/quiz/sessions/complete`; the server grades it again. `POST /quiz/answers/evaluate` is only a fallback for questions that arrive without their answer.

## 2. Routes the app does not use

| Route | What to know |
|---|---|
| `GET /spin-wheel/segments`, `/status`, `POST /spin-wheel/spin` | The app's client for them exists (`spin_wheel/data`, `domain`, `presentation/providers`), but the screen does not use it. See section 3. |
| `POST /change-password-request`, `/change-password-verify` | No screen. |
| `POST /profile/delete` | Used by the Delete account button on branch `feat/play-compliance`, which is not on `main`. It asks for a password, so accounts created with Google cannot use it yet. |
| `POST /auth/signup/send-code`, `/resend-code`, `/verify` | Sign-up with a code. No email is sent yet: the code is in the server log and, outside production, in the response. The app signs up with `/auth/signup`, which does not check the email address. |
| `GET /topics/:topic_id/questions` | Games get their questions when they start. Only tests use the app's client for this route. |
| `GET /profile/options`, `/profile/setup-options` | Class and board lists. The app has its own (section 4). |
| `POST /profile`, `GET /verify-session`, `GET /billing/subscription` | Covered by other routes. |
| `POST /quiz/answer`, `/quiz/sessions/answer` | Older names of `/quiz/answers/evaluate`. |
| `POST /quiz/fifty-fifty`, `/quiz/sessions/fifty-fifty` | Older names of `/quiz/power-ups/fifty-fifty`. |
| `/ws/game` (or `/ws`), `/ws/echo`, `/ws/ping` | WebSocket version of Sudden Death, and a connection test. Zoho Catalyst does not pass WebSockets through. |
| `GET /health`, `/privacy`, `/account-deletion` | Server check and the public pages Google Play asks for. The app does not link to them; branch `feat/play-compliance` links to `/privacy`. |
| `POST /billing/rtdn`, `GET /ads/ssv` | Called by Google, not by the app. |

## 3. Decided on the phone: needs server work

The phone chooses these values, so a changed app could choose others. What is stored only on the phone is lost when the app is reinstalled.

| Feature | Today | Server |
|---|---|---|
| Spin wheel | `rewards/data/rewards_catalog.dart`: ten equally likely prizes, from 10 to 100 coins, and one free spin a day. Paid with `/wallet/credit`. | Routes are ready, with their own odds. Spins are earned there, not given daily, so the rule has to be chosen first. |
| Chests (3, 6 and 10 games) | The phone counts the games and picks the contents. | Only limits how much can be credited at once and per day. |
| Shop avatars, frames and tokens | Fixed list and prices. What a player owns is stored on the phone, and shared by every account used on it. | Takes the coins with `/wallet/debit`, but does not check the price or store what was bought. |
| MCQ Hint and Skip, Match Hint and Auto, Sort It Out Hint and Reveal | The app sets the price and sends it to `/wallet/debit`. | Takes the coins, but does not check the price. |
| Learning progress | Always 0%: `catalog_chapter_datasource.dart` marks every topic as not completed. | None. |
| Achievements, personal best | Worked out and stored on the phone. | None. |
| Friends and School leaderboards | "Coming soon". | None. |
| Multiplayer (branch `feat/multiplayer-rooms`) | Simulated players on the phone. | None. |

## 4. Fixed values in the app

| Value | Where | Note |
|---|---|---|
| Prices of 50:50 (20), +5 seconds (12) and Sudden Death Skip (35) | `mcq_question_view.dart`, `sudden_death_question_view.dart` | The server charges its own price. If that changes, the app shows the wrong number until it reads `price_coins` from `GET /power-ups`. |
| Classes (11th, 12th) and board (Maharashtra State Board) | `profile_setup_screen.dart`, `edit_profile_screen.dart` | The server's list also offers classes and boards that have no questions, so do not switch to it as it is. |
| Subject difficulty: always "Beginner" | `catalog_learning_path_datasource.dart` | `GET /subjects` does not send one. |
| Study notes: "Notes are coming soon" | `topic_learning_screen.dart` | No content exists. |

## 5. Known to be wrong on screen

- **Leaderboard "Resets in…":** Weekly and Monthly never reset; the server counts the last 7 and 30 days. Daily resets at 5:30 AM India time, not at midnight.
- **Home and Subjects** list every subject except Mental Maths twice, once for class 11 and once for class 12, without saying which is which. The server sends the class (`grade`); only the Play screen shows it.
- **Match Shuffle and Sort It Out Undo** are always greyed out in real games.
- **Match and Sort It Out Hint** cost 10 coins and always show the same sentence, because those questions have no hints in the database.

## Removed

- **Forgot password** (three routes) and **game history** (`GET /quiz/history`), on 2026-12-26. The app never used them. A new password reset must send its code by email.
- **WebSocket play:** Sudden Death runs over HTTP (`RestSuddenDeathClient`).
