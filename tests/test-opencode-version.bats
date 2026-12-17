#!/usr/bin/env bats

@test "runtime release-age policy is exposed without a version input" {
  repo_root="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)"
  run python3 - "${repo_root}" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
paths = [
    "action.yml",
    ".github/workflows/opencode-bot.yml",
    ".github/workflows/opencode-review.yml",
]
for path in paths:
    text = (root / path).read_text()
    assert "minimum-release-age:" in text, path
    assert "default: 24h" in text, path
    assert "opencode-version: ${{ inputs.opencode-version" not in text, path
    if path == "action.yml":
        assert "\n  opencode-version:\n" in text  # The resolved-version output remains.
        assert "\n  opencode-version:\n    required:" not in text
        assert "MINIMUM_RELEASE_AGE: ${{ inputs.minimum-release-age }}" in text
    else:
        assert "minimum-release-age: ${{ inputs.minimum-release-age || '24h' }}" in text
        assert "\n      opencode-version:" not in text
config = json.loads((root / ".github/renovate.json").read_text())
managers = config.get("customManagers", [])
assert len(managers) == 1, "Only the pr-loop pr-review pin may use a Renovate customManager; dynamic OpenCode release selection must not need Renovate pins"
manager = managers[0]
assert manager.get("customType") == "regex"
assert manager.get("depNameTemplate") == "dceoy/pr-loop"
assert manager.get("datasourceTemplate") == "github-tags"
assert manager.get("versioningTemplate") == "semver"
assert manager.get("managerFilePatterns") == ["/^action\\.yml$/"]
assert manager.get("autoReplaceStringTemplate") == "default: {{{newDigest}}}  # {{{newValue}}}"
assert len(manager.get("matchStrings", [])) == 1
assert "currentDigest" in manager["matchStrings"][0] and "currentValue" in manager["matchStrings"][0]
rules = config.get("packageRules", [])
automerge_idx = [i for i, r in enumerate(rules) if r.get("automerge") is True]
disable_idx = [i for i, r in enumerate(rules) if r.get("automerge") is False and "dceoy/pr-loop" in (r.get("matchPackageNames") or [])]
assert automerge_idx and disable_idx, "Broad automerge rule must be overridden for dceoy/pr-loop"
assert min(disable_idx) > min(automerge_idx), "pr-loop automerge exclusion must follow the broad automerge rule so it overrides it"
assert config["minimumReleaseAge"] == "1 day"
PY
  [ "${status}" -eq 0 ]
}
