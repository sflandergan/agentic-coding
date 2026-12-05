# OpenCode 2 configuration profiles

## Compose the profile

Show these choices using the templates in the selected release:

| Profile | Source |
| --- | --- |
| `opencode-go` | `templates/opencode/opencode.json` |
| `opencode-go-openai` | Base plus `templates/opencode/models-openai.json` |
| `opencode-go-mistral` | Base plus `templates/opencode/models-mistral.json` |

For an overlay, compose the base and selected overlay with
`jq -s '.[0] * .[1]' <base> <overlay>`. The Mistral profile uses the built-in
`mistral/*` provider. Connect with `/connect` → **Mistral** or `MISTRAL_API_KEY`.

## Preview the profile

Select and [compose the profile](#compose-the-profile).
Resolve the configuration target from the manifest's `opencode:config` entry
using the approved native-agent scope and
[manifest-schema.md](manifest-schema.md). If the target is absent, preview
creating it with the composed profile. If it exists, preview the current and
proposed values for these keys:

- `model` and `default_agent`.
- `agents.<id>.model` and `agents.<id>.mode` wherever the profile sets them,
  including `agents.title.model`.
- `agents.plan.disabled`.

Apply this preview to an existing configuration with or without an `agents`
map. Stop and report the blocking settings if the target has top-level
`agent` or `small_model`, a `provider.mistral-3rd-party` entry, or an active
`mistral-3rd-party/*` model reference. For `agent` or `small_model`, point the
owner to [OpenCode's native configuration guidance](https://opencode.ai/docs/migrate-v1/#ask-opencode-to-migrate).

Present required edits separately from optional replacements of existing
models or variants. A required edit supplies a missing profile value or sets a
profile field needed to configure an agent's role. Encode a variant set by the
profile inside the model identifier as `provider/model#variant`. Include
deletion of an existing separate `variant` key in the preview of the model
replacement that removes it.

Obtain approval for each proposed edit before applying the profile. Keep a
declined model replacement and its variant together. If a required edit is
declined, stop before applying the profile. Merge only approved keys into an
existing file and preserve its other settings.

## Verify the profile

From the selected configuration scope, run `opencode debug config --standalone`
and `opencode debug agents --standalone`. Run from the target repository for
project scope or from release scratch outside the repository for global
scope. Check the configuration sources for the approved values and any
overrides. Confirm the expected toolkit agents resolve with their approved
models and modes.

Record `configuration.opencodeModelProfile` as the selected profile, or
`custom-retained` when a retained model or variant differs from it. Record the
approved configuration contributions and their manifest `sourceHash` values
using [state-file.md](state-file.md).
