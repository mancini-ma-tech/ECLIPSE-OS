#!/bin/bash
# Publish only the already verified ISO from the successful workflow.
set -euo pipefail

mode=${1:-beta}
cd "${2:-dist}"
sha256sum -c SHA256SUMS
iso=ARIA-OS-Genesis-amd64.iso
test -s "$iso"
# GitHub restricts individual release assets to less than 2 GiB.
bytes=$(stat -c %s "$iso")
if (( bytes >= 2147483648 )); then
    echo "ISO exceeds the release asset limit (2 GiB); split distribution is required." >&2
    exit 1
fi

if [ "$mode" = beta ]; then
    tag="v0.2.0-beta.${GITHUB_RUN_NUMBER:?}"
    target=${GITHUB_SHA:?}
    title="ARIA OS 0.2.0 Beta · Genesis Underground (build ${GITHUB_RUN_NUMBER})"
elif [ "$mode" = alpha ]; then
    tag=v0.1.0-alpha
    target=${GITHUB_SHA:?}
else
    echo "Unknown release mode" >&2
    exit 1
fi

repo=${GITHUB_REPOSITORY:?}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
find_release_id() {
    # Retries can find drafts even if GitHub assigned an untagged-* placeholder.
    gh api "repos/$repo/releases" --paginate | jq -r --arg tag "$tag" \
        --arg title "${title:-}" --arg source "Source: $target" \
        --arg validation "Validation: https://github.com/$repo/actions/runs/${GITHUB_RUN_ID:-}" '
        .[] | select(.tag_name == $tag or
            (.draft == true and ($title != "") and .name == $title and
             ((.tag_name // "") | startswith("untagged-")) and
             ((.body // "") | split("\n") | index($source) != null) and
             ((.body // "") | split("\n") | index($validation) != null))) | .id'
}

if [ "$mode" = beta ]; then
    # Ensure the tag points to the exact tested commit; never move it.
    if ! gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha > "$tmp/tag" 2>/dev/null; then
        gh api --method POST "repos/$repo/git/refs" \
            -f ref="refs/tags/$tag" \
            -f sha="$target"
    fi
    if ! gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha > "$tmp/tag" 2>/dev/null; then
        echo "Failed to create tag $tag" >&2
        exit 1
    fi
fi

release_id=$(find_release_id)
if [ -z "$release_id" ]; then
    # Create a new draft release
    release_id=$(gh api --method POST "repos/$repo/releases" \
        -f tag_name="$tag" \
        -f target_commitish="$target" \
        -f name="$title" \
        -f body="Source: $target
Validation: https://github.com/$repo/actions/runs/${GITHUB_RUN_ID:-}" \
        -f draft=true \
        -f prerelease=true | jq -r .id)
fi

asset_api="repos/$repo/releases/$release_id"
for file in dist/*.iso dist/SHA256SUMS; do
    [ -f "$file" ] || continue
    digest=$(sha256sum "$file" | awk '{print $1}')
    size=$(stat -c%s "$file")
    name=$(basename "$file")

    count=$(gh api "$asset_api" --jq '[.assets[] | select(.name == "'"$name"'")] | length')
    if [ "$count" = 0 ]; then
        upload_url=$(gh api "$asset_api" --jq '.upload_url | split("{")[0]')
        expected_url="https://uploads.github.com/repos/$repo/releases/$release_id/assets"
        test "$upload_url" = "$expected_url"
        curl --fail-with-body --silent --show-error --request POST \
            -H "Authorization: Bearer ${GH_TOKEN:?}" \
            -H "Content-Type: application/octet-stream" \
            -H "Accept: application/vnd.github+json" \
            --data-binary @"$file" \
            "$upload_url?name=$name" > "$tmp/upload.json"
    fi
    gh api "$asset_api" | jq -e --arg name "$name" --arg digest "$digest" --argjson size "$size" \
        '.assets | any(.name == $name and .state == "uploaded" and .size == $size and .digest == $digest)' >/dev/null
done

if [ "$mode" = beta ]; then
    # Assign the final tag and publish the exact numeric release; skip on retry.
    test "$(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha)" = "$target"
    gh api "$asset_api" > "$tmp/release.json"
    if jq -e '.draft == true' "$tmp/release.json" >/dev/null; then
        gh api --method PATCH "$asset_api" -f tag_name="$tag" -f target_commitish="$target" \
            -F draft=false -F prerelease=true -f make_latest=false >/dev/null
    fi
fi
test "$(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha)" = "$target"
gh api "$asset_api" | jq -e --arg tag "$tag" '.draft == false and .prerelease == true and .tag_name == $tag' >/dev/null
echo "Published verified assets: https://github.com/$repo/releases/tag/$tag"
