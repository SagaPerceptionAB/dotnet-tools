#!/usr/bin/env bash
# Den lokala grinden: testar det en ändring påverkar, med samma regler som jobbet changes i ci.yml. Körs av .githooks/pre-push
# (slå på den en gång per klon: git config core.hooksPath .githooks) och går att köra för hand.
#
#   eng/check.sh                ändringarna mot origin/main, också det som inte är committat
#   eng/check.sh <bas> <topp>   ändringarna mellan två commits (det pre-push-hooken skickar)
#   eng/check.sh --all          allt
#
# Kör dotnet test för de påverkade lösningarna (shared, testgen, systemmap, Repository.Tests) och dotnet format för de lösningar
# vars C#-filer ändrats. De tunga jobben körs bara i CI: exemplen (Shop.Tests), paketprovet, CodeQL, audit och Windows.
# Beroendena: shared används av systemmap och testgen, systemmap av testgen, och systemmap- och testgentesterna läser exemplen.
# UI-testerna i testgen och systemmap kör Chromium (se README, "Bygga, testa och paketera").
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1

step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'FEL: %s\n' "$*" >&2; exit 1; }

# Vad som ändrats läses med git här, på värden, innan kontrollen flyttar in i containern: i en worktree är .git en fil som pekar på
# ett bibliotek utanför det som monteras in, så git fungerar inte där. Containern får listan i CHECK_CHANGED.
if [ "${1:-}" != --all ] && [ -z "${CHECK_CHANGED+x}" ]; then
  if [ $# -eq 2 ]; then
    CHECK_CHANGED="$(git diff --name-only "$1" "$2")"
  elif [ $# -eq 0 ]; then
    base="$(git merge-base origin/main HEAD)" || fail "hittar inte origin/main (kör git fetch, eller eng/check.sh --all)"
    CHECK_CHANGED="$( { git diff --name-only "$base"; git ls-files --others --exclude-standard; } | sort -u)"
  else
    fail "användning: eng/check.sh [--all | <bas> <topp>]"
  fi
  export CHECK_CHANGED
fi

# Smart App Control i Windows blockerar de DLL:er ett lokalt bygge ger, så dotnet test kan inte köra dem på maskinen. På Windows
# körs därför samma kontroll i .NET SDK-containern, med repot kopierat in utan bin/ och obj/; NuGet-paketen och Chromium cachas
# i volymer. CHECK_NATIVE=1 kör den på maskinen ändå.
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    if [ "${CHECK_NATIVE:-}" != 1 ]; then
      docker info >/dev/null 2>&1 \
        || fail "Docker svarar inte. På Windows körs kontrollen i .NET SDK-containern: starta Docker Desktop (eller CHECK_NATIVE=1)."
      sdk="mcr.microsoft.com/dotnet/sdk:$(sed -n 's/.*"version": *"\([0-9]*\.[0-9]*\)\..*/\1/p' global.json)"
      MSYS_NO_PATHCONV=1 exec docker run --rm -e CHECK_CHANGED -e CHECK_IN_CONTAINER=1 -e PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
        -v "$(cygpath -w "$ROOT"):/mnt/repo:ro" -v dotnet-check-nuget:/root/.nuget/packages -v dotnet-check-playwright:/ms-playwright \
        "$sdk" bash -c 'mkdir /src && tar -C /mnt/repo --exclude=bin --exclude=obj -cf - . | tar -C /src -xf - && cd /src && bash eng/check.sh "$@"' \
        check "$@"
    fi ;;
esac

shared=0 systemmap=0 testgen=0 repository=0 ci_only=0
format=""   # lösningarna vars C#-filer ändrats
everything() {
  shared=1 systemmap=1 testgen=1 repository=1
  format="shared/Shared.slnx testgen/testgen.slnx systemmap/SystemMap.slnx samples/Shop.slnx tests/Repository.Tests/Repository.Tests.csproj"
}
formats() { case " $format " in *" $1 "*) ;; *) format="$format $1" ;; esac; }

if [ "${1:-}" = --all ]; then
  everything
else
  changed="$CHECK_CHANGED"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in
      *.md|docs/*|LICENSE|.github/CODEOWNERS|.github/dependabot.yml|.vscode/*|.githooks/*|eng/check.sh) ;;
      eng/Versions.props|eng/try-packages.sh|eng/check-packages.sh|eng/check-expected-failures.sh) ci_only=1 ;;
      shared/*) shared=1 systemmap=1 testgen=1 ;;
      systemmap/*) systemmap=1 testgen=1 ;;
      testgen/*) testgen=1 ;;
      samples/*) systemmap=1 testgen=1 ci_only=1 ;;
      tests/*) repository=1 ;;
      *) everything ;;
    esac
    case "$f" in
      eng/*) ;;
      *.cs|*.csproj|*.props|*.targets|*.slnx|*.razor|*.cshtml)
        repository=1
        case "$f" in
          shared/*) formats shared/Shared.slnx ;;
          systemmap/*) formats systemmap/SystemMap.slnx ;;
          testgen/*) formats testgen/testgen.slnx ;;
          samples/*) formats samples/Shop.slnx ;;
          tests/*) formats tests/Repository.Tests/Repository.Tests.csproj ;;
        esac ;;
    esac
  done <<< "$changed"
fi

suites=()
[ $shared = 1 ] && suites+=(shared/Shared.slnx)
[ $systemmap = 1 ] && suites+=(systemmap/SystemMap.slnx)
[ $testgen = 1 ] && suites+=(testgen/testgen.slnx)
[ $repository = 1 ] && suites+=(tests/Repository.Tests/Repository.Tests.csproj)

if [ "${#suites[@]}" -eq 0 ] && [ -z "$format" ]; then
  if [ $ci_only = 1 ]; then
    echo "eng/check.sh: det ändrade prövas bara i CI (exemplen eller paketprovet), inget att köra lokalt."
  else
    echo "eng/check.sh: inget som testas lokalt ändrat (dokumentation, editor- eller hookfiler)."
  fi
  exit 0
fi

for s in "${suites[@]+"${suites[@]}"}"; do
  step "dotnet test $s"
  case "${CHECK_IN_CONTAINER:-}:$s" in
    1:systemmap/*|1:testgen/*)
      # Containern har ingen Chromium för UI-testerna; playwright.ps1 i testprojektet installerar den, som i CI.
      dotnet build "$s" --nologo -v q
      ps1="$(ls "${s%%/*}"/tests/*/bin/Debug/net10.0/playwright.ps1 2>/dev/null | head -1)"
      [ -z "$ps1" ] || pwsh "$ps1" install --with-deps chromium >/dev/null
      dotnet test "$s" --nologo -v q --no-build ;;
    *) dotnet test "$s" --nologo -v q ;;
  esac
done

for s in $format; do
  step "dotnet format $s"
  dotnet format whitespace "$s" --verify-no-changes
  dotnet format style "$s" --verify-no-changes
done

[ $ci_only = 0 ] || printf '\nExemplen och paketprovet körs bara i CI.\n'
printf '\neng/check.sh: klart.\n'
