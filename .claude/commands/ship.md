Stage all modified and untracked project files (never include .env, secrets, or binary blobs the user hasn't intentionally tracked). Run `git diff --stat HEAD` and `git status` to understand what changed, then write a concise commit message (1–2 sentences) that accurately describes what was built or fixed — focus on the "why" not the "what". Commit, then push to origin on the current branch.

Do not ask for confirmation. The user has already reviewed and approved the work before running this command.

Follow the commit message style visible in recent `git log` output.

Always append this co-author line to the commit message:
Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
