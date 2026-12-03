# Jmo Suite release workflow

The user wants local development and in-game testing first. Make changes and run
appropriate checks, then tell them to /reload. Ask for confirmation to publish
only after they say the feature is good in-game.

Never upload to CurseForge, advance the publish branch, or push a version tag
without the user's explicit confirmation for that release. Ordinary source
commits and check-only CI on main are allowed during development.

After confirmation, bump JmoSuite.toc, add user-facing release/notes.json changes,
build and test, and push the confirmed source commit to the dedicated publish
branch. That push runs .github/workflows/release.yml and uploads to CurseForge.
Version tags are an alternative publishing trigger and need the same confirmation.

Preserve the JmoSuite folder, TOC basename, saved-variable names, and /jmo commands.
The project name is Jmo Suite. Keep API credentials in GitHub Actions secrets;
never place them in source files, a ZIP, or chat. Release packaging excludes
development files and includes LICENSE.txt, README.txt, NOTICE.txt and CHANGELOG.txt.
