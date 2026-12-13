# Backlog — scalable learning catalog (before adding JEE / NEET)

- [ ] Replace the temporary grade-aware subject picker with a searchable, backend-driven hierarchy: category → learning path (class/stream/exam) → subject → chapter/topic.
- [ ] Add content categories (School Education, Competitive Exams, Skill Development) and learning paths (Class 11 Commerce, Class 12 Commerce, JEE Main, NEET UG, etc.) in the SQL migration repository. Allow non-school content without a mandatory school grade; design the subject/path relationship for shared content.
- [ ] Extend the Go catalog API with stable category/path IDs, metadata, available modes and locked status; keep existing clients compatible.
- [ ] Build a reusable Flutter bottom-sheet selector with search, recent selections, breadcrumbs and saved selection. Use IDs, not display names, for selection.
- [ ] Preserve existing subject codes, question codes, chapters, progress, leaderboard and entitlement relationships. Keep CSV and SQL seed catalogs synchronized; test old and new content before production migration.

Current scope: distinguish Class 11 and Class 12 using the existing API grade field, without changing production data or backend endpoints. Revisit this backlog before onboarding the first competitive-exam dataset.
