#!/usr/bin/env bash

# Release the fork: rebase the yetso branch onto the latest upstream release,
# test it, then push it with a new vX.Y.Z-yetso.N tag. The release workflow
# builds the release from that tag.
#
# If upstream has nothing new but yetso has unreleased commits, it releases
# those as the next yetso.N.
#
# It works out what is left to do from the state of the repo, so after resolving
# a conflict or fixing a failing test, just run it again.

set -euo pipefail

BRANCH=yetso

die() {
    echo "error: $*" >&2
    exit 1
}

push() {
    # Rebasing requires a force push. These options refuse to overwrite commits
    # on origin that were never part of the local branch, even if they have been
    # fetched. --atomic makes sure that the tag isn't pushed without the branch.
    git push --atomic --force-with-lease="$BRANCH" --force-if-includes origin "$BRANCH" "refs/tags/$1"
    echo "Pushed $1: https://github.com/Yetso/lazygit/actions"
}

# Everything is in a function so that bash has read the whole script before the
# rebase replaces this file.
main() {
    cd "$(git rev-parse --show-toplevel)"

    [[ ! -d $(git rev-parse --git-path rebase-merge) ]] ||
        die "a rebase is in progress; finish it (git rebase --continue), then run this again"
    [[ $(git branch --show-current) == "$BRANCH" ]] || die "not on branch $BRANCH"
    [[ -z $(git status --porcelain --untracked-files=no) ]] || die "there are uncommitted changes"

    git fetch --quiet upstream 'refs/tags/v*:refs/tags/v*'

    local latest base
    latest=$(git tag --list 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
    base=$(git describe --tags --abbrev=0 --match 'v*' --exclude '*-*')

    if [[ $base != "$latest" ]]; then
        echo "Rebasing $BRANCH from $base onto $latest"
        git rebase --onto "$latest" "$base" "$BRANCH" ||
            die "resolve the conflicts, run git rebase --continue, then run this again (or git rebase --abort to give up)"
    fi

    local tag
    tag=$(git tag --points-at HEAD --list "$latest-yetso.*" | sort -V | tail -n 1)
    if [[ -n $tag ]]; then
        if [[ -n $(git ls-remote origin "refs/tags/$tag") ]]; then
            echo "Nothing to do: $tag is already released"
        else
            echo "$tag exists but isn't on origin yet"
            push "$tag"
        fi
        return
    fi

    local last
    last=$(git tag --list "$latest-yetso.*" | sort -V | tail -n 1)
    tag="$latest-yetso.$((${last##*-yetso.} + 1))"

    echo "Testing"
    go generate ./...
    [[ -z $(git status --porcelain --untracked-files=no) ]] ||
        die "generated files were out of date; commit the changes, then run this again"
    go test ./...

    echo
    echo "$tag is $latest plus:"
    git log --reverse --format='  %h %s' "$latest..HEAD"
    local answer
    read -rp "Tag and push it? [y/N] " answer
    [[ $answer == [yY] ]] || die "not released; run this again when you're ready"

    git tag -s "$tag" -m "Release $tag"
    push "$tag"
}

main "$@"
