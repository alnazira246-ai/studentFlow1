#!/usr/bin/env bash
# Copy everything from this folder into your cloned GitHub repo, then run:
set -e
git checkout -b member-2-services-parser
git add .
git commit -m "feat(services,parser): add StudentFlow services, planner, EBNF grammar, recursive-descent parser & AST"
git push -u origin member-2-services-parser
echo "Pushed branch member-2-services-parser! Open a Pull Request -> main on GitHub."
