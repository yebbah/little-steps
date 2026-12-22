# Deferred items

How work that is parked instead of fixed is tracked. The rule (one `deferred` issue per item, with an origin, a target date and a remediation) is in [CONTRIBUTING.md](CONTRIBUTING.md#deferred-items); this page is the process and the places involved. The issue is the only place to read the status of an item.

## What counts as deferred

- A review finding routed to "defer" in the story's Review Triage Log.
- A known issue or limitation that ships with the story.
- A security follow-up that does not block (for example a hardening step, or a tool update not adopted yet).

Not deferrable: anything whose completion would change a spec, or that leaves the code differing from a spec. That follows [Spec first](CONTRIBUTING.md#spec-first): update the spec, or fix the code, before the story closes.

## Where things live

| Place | Role | Who reads it |
|---|---|---|
| GitHub issue, label `deferred` | The tracker: what, why, remediation, target date, status. One per item. | People |
| `.specs/implementation-artifacts/deferred-work.md` | A thin index: one line per item with the issue number and the target date. No details. | People scanning the backlog |
| Story changelog and security report | Link to the issues, instead of only naming the items. | Reviewers |

## Process

1. **Create the issue** before the story's last commit, from the template `.github/ISSUE_TEMPLATE/deferred.md`. The body starts with `Origin: #<story issue>`. Add the label `deferred`. Add the item to the origin issue's task list, so the story shows its deferred items.
2. **Set the target date** from the table below, and write a remediation: what to change, who owns it (story or epic), and how to tell it is done.
3. **Add one index line** to `deferred-work.md`: `- #<issue>  <target date>  <short title>  (origin #<story issue>)`.
4. **Link the issue** from the story's changelog ("Deferred and known issues") and security report ("Residual risks").
5. **Mark the triage row.** In the story's Review Triage Log, write the issue number in the route of every `defer` row (`defer #65`). Do not write "logged in deferred-work.md": the index has no details and changes.
6. **Close the loop.** When the work is done, close the issue, remove the index line. The epic retrospective reviews every open `deferred` issue whose target date has passed, and the release note lists the ones still open.

## Keeping it fresh (one command, at story finish)

Run it before the last commit and fix any difference: open issues missing from the index, or index lines whose issue is closed.

```sh
diff <(gh issue list -l deferred -s open -L 200 --json number -q '.[].number' | sort -n) \
     <(grep -oE '^- #[0-9]+' .specs/implementation-artifacts/deferred-work.md | tr -dc '0-9\n' | sort -n)
```

Nothing else is rewritten: closed stories keep their spec, changelog and report as written, and the issue is the live status. Only the `defer` route in the triage log gets an issue number (step 5), so a reader can follow it from the frozen record to the live item.

## Suggested remediation periods

Shorten when the item is risky. Lengthen only with a reason written in the issue.

| Kind | Target |
|---|---|
| Security follow-up that does not block | 30 days |
| Correctness or test gap in shipped scripts or code | 60 days, or the story that owns the area if sooner |
| Cleanup, documentation, policy decision | 90 days, or the next epic retrospective |

## History

Until Story 26.1 the web stack had a vulnerability scan with written exceptions (`security/exceptions.yaml`), each matched by one `deferred` issue with the same expiry. The iPhone app has no dependencies to scan and the secret scan has no exceptions (see [security/README.md](../security/README.md)), so that part of the process is gone; it is kept under the tag `archive/web-stack`.
