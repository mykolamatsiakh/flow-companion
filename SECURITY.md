# Security

Please report security issues privately to the maintainer via GitHub
(Security › Report a vulnerability) rather than in a public issue.

The scripts never print the Flow API key and pass it to curl through a private temp file.
`.env` and pulled flows (`active-development/`) are git-ignored.
