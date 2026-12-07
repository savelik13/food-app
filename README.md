# מה מבשלים?

Weekly cooking app for the two of us: our recipes, new recipe ideas, this week's batch and a shared shopping list. Hebrew, right-to-left, works on iPhone and Android.

## Current version

Both phones share one set of data in Supabase. Each phone asks once for the household code, which is shown by running `supabase/setup.sql` in the Supabase SQL Editor. Never put the code in this public repository.

## Updating the site

1. Edit `mockup/index.html`.
2. Run `node build.mjs`, which rebuilds the website in `docs/`.
3. Commit and push to `main`. GitHub Pages publishes `docs/` within a minute or two.
