# Azure DevOps permissions model

|                     |                                            |
| ------------------- | ------------------------------------------ |
| **Owner**           | Platform engineering (halimat.o)           |
| **Last reviewed**   | 2026-12-25                                 |
| **Review cadence**  | Quarterly                                  |
| **Source of truth** | `scripts/setup/02b`–`02d` (access as code) |

## 1. Principles

1. **Group-based access only.** Permissions are granted to Entra ID groups, never to individual users.
2. **Entra ID is the identity source of truth.** Azure DevOps stores which group holds which role; who is in each group lives only in Entra ID.
3. **Least privilege.** Each persona gets the lowest role that lets them do their job. Team leads are not Project Administrators.
4. **Team isolation.** Each product team has no access to another team's project.
5. **Licensing is separate from authorization.** Group rules assign licences; project roles assign permissions.
6. **Everything as code.** Org, project and permission setup is scripted, idempotent and version-controlled.

## 2. Identity architecture

- Azure DevOps organization `halimat-devsecops-platform` is connected to Microsoft Entra ID (`onyekaemesgmail.onmicrosoft.com`).
- All access uses **work accounts in the directory**. Personal Microsoft accounts are not used, because they caused identity mismatches and owner lockout during setup (see section 11).

## 3. Personas and Entra ID groups

| Entra group            | Persona                                                 | Test member  | Licence     |
| ---------------------- | ------------------------------------------------------- | ------------ | ----------- |
| sg-ado-platform-admins | Platform team: templates, agent pools, org settings     | halimat.o    | Basic       |
| sg-ado-appsec          | Security champions: policy, waivers, required reviewers | sam.appsec   | Basic       |
| sg-ado-alpha-leads     | Team Alpha leads: approve production deploys            | lead.alpha   | Basic       |
| sg-ado-alpha-devs      | Team Alpha developers                                   | dev.alpha    | Basic       |
| sg-ado-bravo-leads     | Team Bravo leads                                        | (none yet)   | —           |
| sg-ado-bravo-devs      | Team Bravo developers                                   | dev.bravo    | Basic       |
| sg-ado-auditors        | Read-only reviewers                                     | audit.reader | Stakeholder |

## 4. Role mapping

| Entra group               | Organization                      | platform-engineering   | team-alpha-payments | team-bravo-web |
| ------------------------- | --------------------------------- | ---------------------- | ------------------- | -------------- |
| sg-ado-platform-admins    | Project Collection Administrators | Project Administrators | via org role        | via org role   |
| sg-ado-appsec             | —                                 | Contributors           | Readers             | Readers        |
| sg-ado-alpha-leads / devs | —                                 | Readers                | Contributors        | **No access**  |
| sg-ado-bravo-leads / devs | —                                 | Readers                | **No access**       | Contributors   |
| sg-ado-auditors           | —                                 | Readers                | Readers             | Readers        |

Product teams can read the platform project, so the security templates they must use are transparent to them, but only the platform team and AppSec can change them.

## 5. Licensing

- Licences are assigned by **Entra group rules** at organization level, with no project access in the rule (project access is managed only by script, to keep one source of truth).
- **Just-in-time provisioning:** a user appears in Azure DevOps and consumes a licence only on first sign-in.
- Free tier: 5 Basic users. Auditors use Stakeholder (free, unlimited).

## 6. Organization-level controls

| Area      | Setting                                          | Value                |
| --------- | ------------------------------------------------ | -------------------- |
| Policies  | Third-party application access via OAuth         | Off                  |
| Policies  | SSH authentication                               | Off                  |
| Policies  | Log audit events                                 | On                   |
| Policies  | Allow public projects                            | Off                  |
| Pipelines | Classic build and release pipelines              | Disabled             |
| Pipelines | Variables settable at queue time                 | Limited              |
| Pipelines | Job authorization scope                          | Current project only |
| Pipelines | Protect access to repositories in YAML pipelines | On                   |
| Pipelines | Anonymous access to badges                       | Disabled             |

## 7. Joiner, mover, leaver

| Event  | Action                                                | Effect                                              |
| ------ | ----------------------------------------------------- | --------------------------------------------------- |
| Joiner | Add the user to the right Entra group                 | Licence and project access granted at first sign-in |
| Mover  | Move the user between Entra groups                    | Old access removed, new access granted              |
| Leaver | Disable the Entra account and remove group membership | All Azure DevOps access ends, licence released      |

No Azure DevOps change is needed for any of these.

## 8. Privileged access

- **Organization administration** is held by the sg-ado-platform-admins group, plus the organization owner.
- **Entra ID roles** for the platform engineer are limited to Groups Administrator, User Administrator and Application Administrator, not Global Administrator.
- **Subscription access:** Owner on the lab subscription, for agent and deployment infrastructure.
- In production, two monitored break-glass accounts would hold Global Administrator. In this lab, the tenant owner keeps that role.

**Test accounts:** created with random passwords that are never stored, reset only when needed, forced to change at first sign-in, and disabled when not in use.

## 9. Verification

| Test                                       | Expected                                          | Result | Evidence                                   |
| ------------------------------------------ | ------------------------------------------------- | ------ | ------------------------------------------ |
| dev.bravo views the organization           | Sees only platform-engineering and team-bravo-web | Pass   | `evidence/02e-bravo-project-list.png`      |
| dev.bravo opens team-alpha-payments        | Denied: "[paste exact message]"                   | Pass   | `evidence/02e-bravo-denied-alpha.png`      |
| dev.bravo opens platform-engineering repos | Read only, cannot push                            | Pass   | `evidence/02e-bravo-readonly-platform.png` |
| dev.bravo licence source                   | Basic, assigned by group rule                     | Pass   | `az devops user list` output               |

## 10. Access review

Quarterly, using the audit script (planned in Phase 8):

- No users with direct project role assignments (groups only)
- Project Collection Administrators contains only sg-ado-platform-admins and the owner
- No product-team group holds a role in another team's project
- Licences match group rules; no unused Basic licences

## 11. Decisions and lessons learned

- **Work accounts, not personal accounts.** Connecting an organization created by a personal Microsoft account to Entra ID caused identity mismatches and owner lockout. The organization was recreated by a work account inside the directory, so it is directory-backed from creation.
- **Idempotent setup scripts.** A bug (using bash's reserved `GROUPS` variable) created stray groups. They were removed, the script was fixed, and ShellCheck linting is planned for the pipeline.

## 12. Planned controls (later phases)

- Required-template checks on service connections, environments and agent pools
- Branch policies with required reviewers (AppSec on infrastructure paths)
- Environment approvals by team leads, and an AppSec-approved waiver process

## Change log

| Date       | Change                    |
| ---------- | ------------------------- |
| 2026-12-25 | Initial permissions model |
