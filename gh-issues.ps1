# =============================================================================
# gh-issues.ps1
# Creates all milestones, labels, issues, and sub-issues for household-partners
# using the GitHub CLI (gh).
#
# Prerequisites:
#   gh auth login
#   Set $REPO below to your actual "owner/repo" value.
# =============================================================================

param(
    [string]$Repo,
    [switch]$DryRun
)

# Auto-detect repo from git remote if not supplied
if (-not $Repo) {
    $remoteUrl = git remote get-url origin 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Could not detect git remote. Run from inside the repo or pass -Repo owner/name"
        exit 1
    }
    # Handles both HTTPS (https://github.com/owner/repo.git) and SSH (git@github.com:owner/repo.git)
    if ($remoteUrl -match 'github\.com[:/](.+?)(?:\.git)?$') {
        $Repo = $Matches[1]
    } else {
        Write-Error "Remote URL '$remoteUrl' does not look like a GitHub remote. Pass -Repo owner/name explicitly."
        exit 1
    }
}

$REPO = $Repo

Write-Host "`n=== household-partners GitHub setup ===" -ForegroundColor Cyan
Write-Host "Target repo: $REPO`n"
if ($DryRun) { Write-Host "[DRY RUN] No changes will be made.`n" -ForegroundColor Magenta }

# Verify gh is authenticated
if (-not $DryRun) {
    gh auth status 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Not authenticated. Run: gh auth login"
        exit 1
    }
}

# ---------------------------------------------------------------------------
# Helper: safe issue-create that prints progress and returns issue number
# ---------------------------------------------------------------------------
function New-Issue {
    param(
        [string]$Title,
        [string]$Body,
        [string]$Labels,
        [string]$Assignees = "jayanti-neu,mnichols08",
        [string]$Milestone
    )
    if ($DryRun) {
        Write-Host "  [DRY RUN] gh issue create --title '$Title' --label '$Labels' --milestone $Milestone" -ForegroundColor Magenta
        return "0"
    }
    Write-Host "  Creating issue: $Title" -ForegroundColor Gray
    $output = gh issue create `
        --repo $REPO `
        --title $Title `
        -b $Body `
        --label $Labels `
        --assignee $Assignees `
        --milestone $Milestone 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "  Failed to create: $Title"
        Write-Warning "    Error: $output"
        return "0"
    }
    # Extract issue number from URL: https://github.com/owner/repo/issues/123
    if ($output -match '#(\d+)') {
        return $Matches[1]
    }
    return "0"
}

# ---------------------------------------------------------------------------
# Helper: link a sub-issue to a parent
# ---------------------------------------------------------------------------
function Add-SubIssue {
    param([string]$ParentNum, [string]$ChildNum)
    if ($DryRun) {
        Write-Host "  [DRY RUN] gh api repos/$REPO/issues/$ParentNum/sub_issues --method POST -f sub_issue_id=$ChildNum" -ForegroundColor Magenta
        return
    }
    gh api repos/$REPO/issues/$ParentNum/sub_issues `
        --method POST `
        -f sub_issue_id=$ChildNum | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Warning "  Failed to link sub-issue $ChildNum to $ParentNum" }
}

# =============================================================================
# STEP 1 — Labels
# =============================================================================
Write-Host "=== Step 1: Creating labels ===" -ForegroundColor Cyan

$labels = @(
    @{ name = "epic";       color = "6E40C9"; desc = "Milestone-level epic tracking issue" },
    @{ name = "user-story"; color = "0075CA"; desc = "User-facing story issue" },
    @{ name = "task";       color = "E4E669"; desc = "Implementable sub-issue under a user story" },
    @{ name = "backend";    color = "D4C5F9"; desc = "Server, API, or data layer work" },
    @{ name = "frontend";   color = "BFD4F2"; desc = "UI, components, or client state work" },
    @{ name = "infra";      color = "C2E0C6"; desc = "Deployment, cron jobs, backups, service worker" },
    @{ name = "offline";    color = "FEF2C0"; desc = "IndexedDB, sync queue, or PWA concerns" },
    @{ name = "auth";       color = "F9D0C4"; desc = "Authentication or authorization changes" },
    @{ name = "data-model"; color = "FBCA04"; desc = "Schema or migration work" },
    @{ name = "realtime";   color = "E99695"; desc = "Socket.IO, SSE, or push update concerns" },
    @{ name = "blocked";    color = "B60205"; desc = "Waiting on another issue or decision" }
)

foreach ($l in $labels) {
    if ($DryRun) {
        Write-Host "  [DRY RUN] gh label create '$($l.name)' --color $($l.color)" -ForegroundColor Magenta
    } else {
        Write-Host "  Label: $($l.name)" -ForegroundColor Gray
        gh label create $l.name --color $l.color --description $l.desc --repo $REPO --force
    }
}

# =============================================================================
# STEP 2 — Milestones
# =============================================================================
Write-Host "`n=== Step 2: Creating milestones ===" -ForegroundColor Cyan

function New-Milestone {
    param([string]$Title, [string]$Description)
    if ($DryRun) {
        Write-Host "  [DRY RUN] gh api repos/$REPO/milestones --method POST -f title='$Title'" -ForegroundColor Magenta
        return "0"
    }
    Write-Host "  Milestone: $Title" -ForegroundColor Gray
    $response = gh api repos/$REPO/milestones `
        --method POST `
        -f title=$Title `
        -f description=$Description 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "  Failed to create milestone: $Title"
        Write-Warning "    Error: $response"
        return "0"
    }
    # Try to extract number from JSON response
    if ($response -match '"number"\s*:\s*(\d+)') {
        return $Matches[1]
    }
    return "0"
}

$M1 = New-Milestone "Epic 1: Foundations & Infrastructure" `
    "Project scaffold, auth, household model, profiles, roles, and basic navigable shell. Phase: MVP"
$M2 = New-Milestone "Epic 2: Task Engine" `
    "Task templates, recurrence generation, completion logging, today view, and household pool tasks. Phase: MVP"
$M3 = New-Milestone "Epic 3: Lists & Calendar" `
    "Shared lists, basic calendar events, agenda views, and dashboard integration. Phase: MVP"
$M4 = New-Milestone "Epic 4: Offline & Installability" `
    "Service worker, IndexedDB cache, write queue, PWA install, and backup/restore. Phase: MVP"
$M5 = New-Milestone "Epic 5: Refinement & Phase 1.5" `
    "Notifications, weekly planning, meal planning, streaks, wallboard mode, and optional external calendar sync. Phase: 1.5"

Write-Host "  Milestones: M1=$M1  M2=$M2  M3=$M3  M4=$M4  M5=$M5" -ForegroundColor DarkGray

# =============================================================================
# STEP 3 — User Story Issues
# =============================================================================
Write-Host "`n=== Step 3: Creating user story issues ===" -ForegroundColor Cyan

# --- Epic 1 ---
Write-Host "`n-- Epic 1 stories --" -ForegroundColor Yellow

$S11 = New-Issue `
    "ISSUE 1.1 — Project scaffold and deployment baseline" `
    "**User story:** As a developer, I want a working full-stack project structure so that all future features have a consistent, deployable foundation.`n`n**Acceptance criteria:** App runs end-to-end locally; all environment config is externalised; CI baseline is in place." `
    "user-story,infra" "jayanti-neu,mnichols08" $M1

$S12 = New-Issue `
    "ISSUE 1.2 — Household creation" `
    "**User story:** As a household admin, I want to create my household so that all data has a top-level owner and members can be grouped under it.`n`n**Acceptance criteria:** Admin can create a household with a name; all subsequent data is scoped to that household; only one household exists." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M1

$S13 = New-Issue `
    "ISSUE 1.3 — Authentication and authorization" `
    "**User story:** As a household admin, I want password-based login and role enforcement so that only authorized members can access or modify data.`n`n**Acceptance criteria:** Login issues a session token; all protected routes enforce role; invalid or missing tokens are rejected." `
    "user-story,auth" "jayanti-neu,mnichols08" $M1

$S14 = New-Issue `
    "ISSUE 1.4 — Member profiles" `
    "**User story:** As a household member, I want a profile so that tasks, history, and the dashboard can be personalized to me.`n`n**Acceptance criteria:** Each user has a profile with a display name and color; a shared household profile (no login) exists; profile color appears throughout the UI." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M1

$S15 = New-Issue `
    "ISSUE 1.5 — App shell and navigation" `
    "**User story:** As a household member, I want a navigable app shell so that I can move between sections quickly from any device.`n`n**Acceptance criteria:** Navigation reaches all top-level sections; routes are deep-linkable; wallboard route hides all navigation chrome." `
    "user-story,frontend" "jayanti-neu,mnichols08" $M1

# --- Epic 2 ---
Write-Host "`n-- Epic 2 stories --" -ForegroundColor Yellow

$S21 = New-Issue `
    "ISSUE 2.1 — Task template creation" `
    "**User story:** As a household admin, I want to create recurring and one-time task templates so that responsibilities are defined once and scheduled automatically.`n`n**Acceptance criteria:** Admin can create a template with all fields; recurrence rules produce correct instances; templates can be edited or deactivated." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M2

$S22 = New-Issue `
    "ISSUE 2.2 — Recurrence engine" `
    "**User story:** As a developer, I want a recurrence engine so that taskInstances are generated from templates on a rolling schedule.`n`n**Acceptance criteria:** Nightly job produces correct instances 60-90 days ahead; edge cases pass unit tests; edit-this-and-all-future works correctly." `
    "user-story,backend,infra" "jayanti-neu,mnichols08" $M2

$S23 = New-Issue `
    "ISSUE 2.3 — Today view and task completion" `
    "**User story:** As a household member, I want to see all tasks due today and complete them in one tap so that daily responsibilities are clear and fast to check off.`n`n**Acceptance criteria:** Dashboard shows all due tasks grouped by profile; one tap completes a task and creates a log; task state is reflected immediately on all devices." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M2

$S24 = New-Issue `
    "ISSUE 2.4 — Household pool task claiming" `
    "**User story:** As a household member, I want to claim an unassigned household task so that shared responsibilities get done without ambiguity.`n`n**Acceptance criteria:** Any member can claim an unclaimed pool task; double-claiming is blocked; all devices reflect the claim in real time." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M2

$S25 = New-Issue `
    "ISSUE 2.5 — Routine blocks" `
    "**User story:** As a household admin, I want to group habit-style tasks into named routine blocks (morning, bedtime) so that daily sequences are easy to review and complete together.`n`n**Acceptance criteria:** Admin can create a routine block with a time-of-day and assigned tasks; block appears as a collapsible group on the today view; single action completes the block." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M2

$S26 = New-Issue `
    "ISSUE 2.6 — Completion history" `
    "**User story:** As a household member, I want to view a history of completed tasks so that streaks, missed days, and recent activity are visible.`n`n**Acceptance criteria:** History view shows completions by day with profile attribution; data is filterable; query performance is acceptable on local hardware." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M2

# --- Epic 3 ---
Write-Host "`n-- Epic 3 stories --" -ForegroundColor Yellow

$S31 = New-Issue `
    "ISSUE 3.1 — Shared household lists" `
    "**User story:** As a household member, I want shared lists (groceries, supplies, errands) so that anything the household needs is in one place.`n`n**Acceptance criteria:** Any member can create, check, add to, and delete from any list; changes appear on all devices in real time." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M3

$S32 = New-Issue `
    "ISSUE 3.2 — Calendar events" `
    "**User story:** As a household member, I want to view and add shared calendar events so that appointments and obligations are visible to everyone.`n`n**Acceptance criteria:** Members can create, edit, and delete events; day, week, and agenda views all render correctly." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M3

$S33 = New-Issue `
    "ISSUE 3.3 — Dashboard calendar integration" `
    "**User story:** As a household member, I want today's events to appear on the dashboard so that I don't need to switch to the calendar view for a quick check.`n`n**Acceptance criteria:** Dashboard shows today's and tomorrow's events; event time, title, location, and profile color are visible." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M3

$S34 = New-Issue `
    "ISSUE 3.4 — Event-task relationships" `
    "**User story:** As a household member, I want tasks to optionally reference a calendar event so that related preparation work is connected.`n`n**Acceptance criteria:** Tasks can be linked to an event; task detail view shows the linked event title and time." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M3

# --- Epic 4 ---
Write-Host "`n-- Epic 4 stories --" -ForegroundColor Yellow

$S41 = New-Issue `
    "ISSUE 4.1 — Offline read access" `
    "**User story:** As a household member, I want the app to load and display cached data when offline so that I can still see today's tasks, lists, and events without a network connection.`n`n**Acceptance criteria:** Dashboard fully renders from cache when offline; an 'offline' indicator is visible; no blank sections appear." `
    "user-story,offline" "jayanti-neu,mnichols08" $M4

$S42 = New-Issue `
    "ISSUE 4.2 — Offline write queue and sync" `
    "**User story:** As a household member, I want actions taken while offline to be saved and synced when I reconnect so that completions and list updates are not lost.`n`n**Acceptance criteria:** Completions and list edits made offline are applied on reconnect; conflicts are surfaced to the user." `
    "user-story,offline" "jayanti-neu,mnichols08" $M4

$S43 = New-Issue `
    "ISSUE 4.3 — PWA install" `
    "**User story:** As a household member, I want to install the app on my phone or wall tablet so that it opens like a native app without a browser address bar.`n`n**Acceptance criteria:** App installs on iOS Safari and Android Chrome; standalone mode renders correctly." `
    "user-story,offline,frontend" "jayanti-neu,mnichols08" $M4

$S44 = New-Issue `
    "ISSUE 4.4 — Backup and restore" `
    "**User story:** As a household admin, I want to export the household database and restore it to new hardware so that local data is never permanently lost.`n`n**Acceptance criteria:** Admin can trigger a backup and download the archive; documented restore procedure works on a clean machine; nightly backups run automatically." `
    "user-story,infra" "jayanti-neu,mnichols08" $M4

# --- Epic 5 ---
Write-Host "`n-- Epic 5 stories --" -ForegroundColor Yellow

$S51 = New-Issue `
    "ISSUE 5.1 — Reminders and notifications" `
    "**User story:** As a household member, I want timely reminders so that I don't miss upcoming tasks, overdue items, or routine block start times.`n`n**Acceptance criteria:** In-app banners fire for upcoming and overdue tasks; browser push works where supported; routine block reminders are configurable." `
    "user-story,backend,frontend,infra" "jayanti-neu,mnichols08" $M5

$S52 = New-Issue `
    "ISSUE 5.2 — Weekly planning view" `
    "**User story:** As a household member, I want a weekly overview of tasks and events so that I can plan the week ahead without switching between days.`n`n**Acceptance criteria:** Weekly grid shows tasks by person and day with state colors; events are overlaid; tasks can be rescheduled from the grid." `
    "user-story,frontend" "jayanti-neu,mnichols08" $M5

$S53 = New-Issue `
    "ISSUE 5.3 — Meal planning" `
    "**User story:** As a household member, I want a weekly meal planner so that dinner decisions are made in advance and grocery needs are clear.`n`n**Acceptance criteria:** Household can fill in a 7-day meal grid; entries can be linked to grocery list items; tonight's dinner appears on the dashboard and wallboard." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M5

$S54 = New-Issue `
    "ISSUE 5.4 — Streaks and completion history indicators" `
    "**User story:** As a household member, I want to see streaks and weekly completion summaries so that consistency is visible and motivating.`n`n**Acceptance criteria:** Streak counts are accurate per-profile and per-task; weekly summary card appears on the dashboard; history view renders as a calendar heat-map or list." `
    "user-story,backend,frontend" "jayanti-neu,mnichols08" $M5

$S55 = New-Issue `
    "ISSUE 5.5 — Wallboard mode" `
    "**User story:** As a household member viewing the mounted wall display, I want a dedicated wallboard layout so that the household status is always visible at a glance without requiring interaction.`n`n**Acceptance criteria:** /wallboard route shows all key household state in a large, high-contrast layout; display auto-refreshes without user interaction." `
    "user-story,frontend" "jayanti-neu,mnichols08" $M5

$S56 = New-Issue `
    "ISSUE 5.6 — External calendar sync (optional)" `
    "**User story:** As a household admin, I want to optionally sync a Google or Outlook calendar feed so that external appointments appear alongside household events.`n`n**Acceptance criteria:** Admin can configure a calendar feed URL; synced events appear as read-only in the calendar view with a source badge; sync refreshes on a configurable schedule." `
    "user-story,backend,frontend,infra" "jayanti-neu,mnichols08" $M5

Write-Host "`nStory numbers captured:" -ForegroundColor DarkGray
Write-Host "  S11=$S11 S12=$S12 S13=$S13 S14=$S14 S15=$S15" -ForegroundColor DarkGray
Write-Host "  S21=$S21 S22=$S22 S23=$S23 S24=$S24 S25=$S25 S26=$S26" -ForegroundColor DarkGray
Write-Host "  S31=$S31 S32=$S32 S33=$S33 S34=$S34" -ForegroundColor DarkGray
Write-Host "  S41=$S41 S42=$S42 S43=$S43 S44=$S44" -ForegroundColor DarkGray
Write-Host "  S51=$S51 S52=$S52 S53=$S53 S54=$S54 S55=$S55 S56=$S56" -ForegroundColor DarkGray

# =============================================================================
# STEP 4 — Sub-issues (Tasks)
# Both users always assigned. Alternates primary A(jayanti-neu)/B(mnichols08)
# globally — both assigned to every task regardless.
# =============================================================================
Write-Host "`n=== Step 4: Creating sub-issues ===" -ForegroundColor Cyan

# --- Story 1.1 ---
Write-Host "`n-- Story 1.1 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 1.1.1 — Initialize repo with Node.js/Express backend and React frontend" `
    "**Parent:** Issue 1.1`n`nInitialize monorepo or split layout with both services runnable together." `
    "task,infra" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S11 $T

$T = New-Issue "SUB-ISSUE 1.1.2 — Configure MongoDB connection with environment-based config" `
    "**Parent:** Issue 1.1`n`nNo credentials hardcoded; connection string read from env variables only." `
    "task,backend,data-model" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S11 $T

$T = New-Issue "SUB-ISSUE 1.1.3 — Add ESLint, Prettier, and consistent code style baseline" `
    "**Parent:** Issue 1.1`n`nShared config applied to both backend and frontend packages." `
    "task,infra" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S11 $T

$T = New-Issue "SUB-ISSUE 1.1.4 — Set up PM2 or Docker Compose for local process management" `
    "**Parent:** Issue 1.1`n`nBoth server and client start with a single command; process restarts on crash." `
    "task,infra" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S11 $T

$T = New-Issue "SUB-ISSUE 1.1.5 — Configure Nginx or Caddy as a reverse proxy with optional local TLS" `
    "**Parent:** Issue 1.1`n`nAll traffic routed through proxy; HTTPS optional for LAN access." `
    "task,infra" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S11 $T

$T = New-Issue "SUB-ISSUE 1.1.6 — Add .env.example and document required environment variables" `
    "**Parent:** Issue 1.1`n`nEvery required variable listed with a description; no secrets committed." `
    "task,infra" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S11 $T

# --- Story 1.2 ---
Write-Host "`n-- Story 1.2 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 1.2.1 — Define households MongoDB collection schema" `
    "**Parent:** Issue 1.2`n`nFields: _id, name, createdAt, settings." `
    "task,data-model" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S12 $T

$T = New-Issue "SUB-ISSUE 1.2.2 — Build POST /api/households endpoint with validation" `
    "**Parent:** Issue 1.2`n`nReturns 409 if a household already exists." `
    "task,backend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S12 $T

$T = New-Issue "SUB-ISSUE 1.2.3 — Build household creation UI" `
    "**Parent:** Issue 1.2`n`nName field, optional icon/color picker, submit button." `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S12 $T

$T = New-Issue "SUB-ISSUE 1.2.4 — Enforce single-household constraint for private deployment" `
    "**Parent:** Issue 1.2`n`nAPI and UI both block creating a second household." `
    "task,backend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S12 $T

# --- Story 1.3 ---
Write-Host "`n-- Story 1.3 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 1.3.1 — Define users collection schema with role field" `
    "**Parent:** Issue 1.3`n`nRole values: admin, adult, child, guest." `
    "task,data-model,auth" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S13 $T

$T = New-Issue "SUB-ISSUE 1.3.2 — Implement password hashing (bcrypt) and JWT-based session tokens" `
    "**Parent:** Issue 1.3`n`nPasswords never stored in plain text; tokens have a defined expiry." `
    "task,backend,auth" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S13 $T

$T = New-Issue "SUB-ISSUE 1.3.3 — Build POST /api/auth/login and /api/auth/logout endpoints" `
    "**Parent:** Issue 1.3" `
    "task,backend,auth" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S13 $T

$T = New-Issue "SUB-ISSUE 1.3.4 — Build role-based authorization middleware for all protected routes" `
    "**Parent:** Issue 1.3`n`nMiddleware reusable across all route handlers." `
    "task,backend,auth" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S13 $T

$T = New-Issue "SUB-ISSUE 1.3.5 — Add CSRF protection and input sanitization on all write endpoints" `
    "**Parent:** Issue 1.3`n`nAll mutation endpoints validate against CSRF token; inputs stripped of executable content." `
    "task,backend,auth" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S13 $T

$T = New-Issue "SUB-ISSUE 1.3.6 — Build login screen UI" `
    "**Parent:** Issue 1.3`n`nUsername/password form; redirects to dashboard on success." `
    "task,frontend,auth" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S13 $T

# --- Story 1.4 ---
Write-Host "`n-- Story 1.4 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 1.4.1 — Define profiles collection schema" `
    "**Parent:** Issue 1.4`n`nFields: userId, displayName, color, avatarUrl, role." `
    "task,data-model" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S14 $T

$T = New-Issue "SUB-ISSUE 1.4.2 — Support a shared household profile record (no login, used as task assignee)" `
    "**Parent:** Issue 1.4`n`nSeeded at household creation; not linked to any user account." `
    "task,backend,data-model" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S14 $T

$T = New-Issue "SUB-ISSUE 1.4.3 — Build profiles CRUD API" `
    "**Parent:** Issue 1.4`n`nEndpoints: GET /api/profiles, POST, PATCH /:id, DELETE /:id." `
    "task,backend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S14 $T

$T = New-Issue "SUB-ISSUE 1.4.4 — Build profile creation and management UI in Admin settings" `
    "**Parent:** Issue 1.4" `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S14 $T

$T = New-Issue "SUB-ISSUE 1.4.5 — Show profile color-coding throughout the UI" `
    "**Parent:** Issue 1.4`n`nApplies to task cards, dashboard sections, calendar events, and list items." `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S14 $T

# --- Story 1.5 ---
Write-Host "`n-- Story 1.5 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 1.5.1 — Build responsive app layout with top or bottom navigation" `
    "**Parent:** Issue 1.5`n`nSections: Dashboard, Tasks, Calendar, Lists, Admin." `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S15 $T

$T = New-Issue "SUB-ISSUE 1.5.2 — Implement deep-linkable routes" `
    "**Parent:** Issue 1.5`n`nExamples: /tasks/today, /lists/groceries, /calendar/week." `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S15 $T

$T = New-Issue "SUB-ISSUE 1.5.3 — Build mobile-first layout with large tap targets" `
    "**Parent:** Issue 1.5`n`nAll interactive elements meet minimum 44x44 px touch target size." `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S15 $T

$T = New-Issue "SUB-ISSUE 1.5.4 — Build wallboard-mode route that hides navigation chrome" `
    "**Parent:** Issue 1.5`n`nRoute /wallboard renders full-screen with no nav bar, menu, or admin controls." `
    "task,frontend" "jayanti-neu,mnichols08" $M1
Add-SubIssue $S15 $T

# --- Story 2.1 ---
Write-Host "`n-- Story 2.1 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 2.1.1 — Define taskTemplates collection schema" `
    "**Parent:** Issue 2.1`n`nFields: title, description, category, assigneeMode, recurrenceRule, timeOfDay, priority, points, active, householdId." `
    "task,data-model" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S21 $T

$T = New-Issue "SUB-ISSUE 2.1.2 — Build task template CRUD API" `
    "**Parent:** Issue 2.1`n`nEndpoints: POST /api/tasks/templates, GET, PATCH /:id, DELETE /:id." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S21 $T

$T = New-Issue "SUB-ISSUE 2.1.3 — Build task creation form UI with recurrence picker" `
    "**Parent:** Issue 2.1`n`nAll schema fields exposed; recurrence picker supports daily/weekly/monthly/interval." `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S21 $T

$T = New-Issue "SUB-ISSUE 2.1.4 — Support assignee modes in API and UI" `
    "**Parent:** Issue 2.1`n`nModes: specific profile, rotating assignment, household pool." `
    "task,backend,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S21 $T

$T = New-Issue "SUB-ISSUE 2.1.5 — Support task categories in API and UI" `
    "**Parent:** Issue 2.1`n`nCategories: hygiene, cleaning, kitchen, laundry, pets, shopping, school, other." `
    "task,backend,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S21 $T

# --- Story 2.2 ---
Write-Host "`n-- Story 2.2 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 2.2.1 — Define taskInstances collection schema" `
    "**Parent:** Issue 2.2`n`nFields: templateId, householdId, assigneeProfileId, dueDate, state, claimedBy, createdAt." `
    "task,data-model" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S22 $T

$T = New-Issue "SUB-ISSUE 2.2.2 — Build recurrence rule evaluator" `
    "**Parent:** Issue 2.2`n`nSupports: daily, weekly on specified days, monthly, fixed interval." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S22 $T

$T = New-Issue "SUB-ISSUE 2.2.3 — Build nightly cron job for instance generation" `
    "**Parent:** Issue 2.2`n`nGenerates instances for the next 60-90 days; idempotent if run more than once." `
    "task,infra" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S22 $T

$T = New-Issue "SUB-ISSUE 2.2.4 — Handle skip future instances and edit this and all future edit modes" `
    "**Parent:** Issue 2.2" `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S22 $T

$T = New-Issue "SUB-ISSUE 2.2.5 — Write unit tests for recurrence edge cases" `
    "**Parent:** Issue 2.2`n`nCovers: month boundaries, daylight saving transitions, skip logic, leap years." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S22 $T

# --- Story 2.3 ---
Write-Host "`n-- Story 2.3 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 2.3.1 — Build GET /api/dashboard/today endpoint" `
    "**Parent:** Issue 2.3`n`nResponse includes: tasks grouped by profile and time block, today's events, unread list activity." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S23 $T

$T = New-Issue "SUB-ISSUE 2.3.2 — Build Today/Dashboard view with per-profile and household sections" `
    "**Parent:** Issue 2.3" `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S23 $T

$T = New-Issue "SUB-ISSUE 2.3.3 — Build one-tap task completion with immediate optimistic UI update" `
    "**Parent:** Issue 2.3`n`nUI updates before server response; rolls back on error." `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S23 $T

$T = New-Issue "SUB-ISSUE 2.3.4 — Build POST /api/tasks/instances/:id/complete endpoint" `
    "**Parent:** Issue 2.3`n`nCreates an immutable completionLog record; idempotent by instance ID." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S23 $T

$T = New-Issue "SUB-ISSUE 2.3.5 — Display full task state set in the UI" `
    "**Parent:** Issue 2.3`n`nStates: upcoming, due now, completed, overdue, skipped/excused — each visually distinct." `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S23 $T

# --- Story 2.4 ---
Write-Host "`n-- Story 2.4 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 2.4.1 — Build POST /api/tasks/instances/:id/claim endpoint" `
    "**Parent:** Issue 2.4`n`nAssigns claimedBy to the requesting profile; returns 409 if already claimed." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S24 $T

$T = New-Issue "SUB-ISSUE 2.4.2 — Show unclaimed pool tasks in a dedicated dashboard section" `
    "**Parent:** Issue 2.4" `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S24 $T

$T = New-Issue "SUB-ISSUE 2.4.3 — Prevent double-claiming and show current claimer to other members" `
    "**Parent:** Issue 2.4" `
    "task,backend,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S24 $T

$T = New-Issue "SUB-ISSUE 2.4.4 — Broadcast claim event via Socket.IO or SSE" `
    "**Parent:** Issue 2.4`n`nAll connected clients update the claimed task state without a full page reload." `
    "task,backend,realtime" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S24 $T

# --- Story 2.5 ---
Write-Host "`n-- Story 2.5 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 2.5.1 — Define routineBlocks collection schema" `
    "**Parent:** Issue 2.5`n`nFields: name, timeOfDay, profileId, taskTemplateIds[], householdId." `
    "task,data-model" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S25 $T

$T = New-Issue "SUB-ISSUE 2.5.2 — Build routine block CRUD API" `
    "**Parent:** Issue 2.5" `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S25 $T

$T = New-Issue "SUB-ISSUE 2.5.3 — Show routine blocks as collapsible groups in the today view" `
    "**Parent:** Issue 2.5" `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S25 $T

$T = New-Issue "SUB-ISSUE 2.5.4 — Support completing an entire routine block in a single action" `
    "**Parent:** Issue 2.5`n`nMarks all incomplete instances in the block as complete in one request." `
    "task,frontend,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S25 $T

# --- Story 2.6 ---
Write-Host "`n-- Story 2.6 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 2.6.1 — Define completionLogs collection schema (immutable)" `
    "**Parent:** Issue 2.6`n`nFields: taskInstanceId, profileId, completedAt, note. Records are never updated or deleted." `
    "task,data-model" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S26 $T

$T = New-Issue "SUB-ISSUE 2.6.2 — Build GET /api/history endpoint" `
    "**Parent:** Issue 2.6`n`nFilterable by: profile, date range, category." `
    "task,backend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S26 $T

$T = New-Issue "SUB-ISSUE 2.6.3 — Build history view listing completions by day with profile attribution" `
    "**Parent:** Issue 2.6" `
    "task,frontend" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S26 $T

$T = New-Issue "SUB-ISSUE 2.6.4 — Add indexes on completionLogs by profileId and completedAt" `
    "**Parent:** Issue 2.6" `
    "task,data-model" "jayanti-neu,mnichols08" $M2
Add-SubIssue $S26 $T

# --- Story 3.1 ---
Write-Host "`n-- Story 3.1 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 3.1.1 — Define lists and listItems collection schemas" `
    "**Parent:** Issue 3.1`n`nList fields: listId, householdId, name, type. Item fields: text, checked, quantity, category, addedBy, updatedAt." `
    "task,data-model" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S31 $T

$T = New-Issue "SUB-ISSUE 3.1.2 — Build lists CRUD API" `
    "**Parent:** Issue 3.1`n`nEndpoints: GET /api/lists, POST, PATCH /api/lists/:id/items, DELETE." `
    "task,backend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S31 $T

$T = New-Issue "SUB-ISSUE 3.1.3 — Build lists view with tabs or cards per list collection" `
    "**Parent:** Issue 3.1`n`nList types to surface: Groceries, Supplies, Errands, Packing, School." `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S31 $T

$T = New-Issue "SUB-ISSUE 3.1.4 — Build check/uncheck, quick-add, and delete item interactions" `
    "**Parent:** Issue 3.1" `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S31 $T

$T = New-Issue "SUB-ISSUE 3.1.5 — Broadcast list changes via realtime channel" `
    "**Parent:** Issue 3.1`n`nAll connected clients update the list state without a page reload." `
    "task,backend,realtime" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S31 $T

# --- Story 3.2 ---
Write-Host "`n-- Story 3.2 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 3.2.1 — Define events collection schema" `
    "**Parent:** Issue 3.2`n`nFields: title, startAt, endAt, allDay, location, notes, profileId, householdId." `
    "task,data-model" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S32 $T

$T = New-Issue "SUB-ISSUE 3.2.2 — Build events CRUD API" `
    "**Parent:** Issue 3.2`n`nEndpoints: GET /api/calendar/events, POST, PATCH /:id, DELETE /:id." `
    "task,backend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S32 $T

$T = New-Issue "SUB-ISSUE 3.2.3 — Build calendar day view" `
    "**Parent:** Issue 3.2" `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S32 $T

$T = New-Issue "SUB-ISSUE 3.2.4 — Build calendar week view" `
    "**Parent:** Issue 3.2" `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S32 $T

$T = New-Issue "SUB-ISSUE 3.2.5 — Build agenda/list view for upcoming events" `
    "**Parent:** Issue 3.2" `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S32 $T

$T = New-Issue "SUB-ISSUE 3.2.6 — Support all-day events and timed events with start/end in API and UI" `
    "**Parent:** Issue 3.2" `
    "task,backend,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S32 $T

# --- Story 3.3 ---
Write-Host "`n-- Story 3.3 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 3.3.1 — Include today's and tomorrow's events in GET /api/dashboard/today response" `
    "**Parent:** Issue 3.3" `
    "task,backend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S33 $T

$T = New-Issue "SUB-ISSUE 3.3.2 — Build event summary component in the dashboard layout" `
    "**Parent:** Issue 3.3" `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S33 $T

$T = New-Issue "SUB-ISSUE 3.3.3 — Show event time, title, location, and associated profile color in dashboard" `
    "**Parent:** Issue 3.3" `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S33 $T

# --- Story 3.4 ---
Write-Host "`n-- Story 3.4 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 3.4.1 — Add optional eventRef field to taskTemplates schema" `
    "**Parent:** Issue 3.4" `
    "task,data-model" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S34 $T

$T = New-Issue "SUB-ISSUE 3.4.2 — Show linked event context on task detail view" `
    "**Parent:** Issue 3.4`n`nDisplays linked event title and time; navigates to event on tap." `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S34 $T

$T = New-Issue "SUB-ISSUE 3.4.3 — Allow selecting an event when creating or editing a task" `
    "**Parent:** Issue 3.4`n`nEvent picker scoped to household's upcoming events." `
    "task,frontend" "jayanti-neu,mnichols08" $M3
Add-SubIssue $S34 $T

# --- Story 4.1 ---
Write-Host "`n-- Story 4.1 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 4.1.1 — Register a service worker for static asset caching (app shell strategy)" `
    "**Parent:** Issue 4.1" `
    "task,infra,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S41 $T

$T = New-Issue "SUB-ISSUE 4.1.2 — Implement IndexedDB cache for active household data" `
    "**Parent:** Issue 4.1`n`nCache targets: household metadata, active task templates, task instances (past 7 days + next 90 days), lists and items, upcoming events, user/profile data." `
    "task,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S41 $T

$T = New-Issue "SUB-ISSUE 4.1.3 — Build offline fallback UI state with offline indicator" `
    "**Parent:** Issue 4.1`n`nIndicator is visible but non-intrusive; does not block reading cached content." `
    "task,frontend,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S41 $T

$T = New-Issue "SUB-ISSUE 4.1.4 — Ensure dashboard renders from cache with no blank sections when offline" `
    "**Parent:** Issue 4.1`n`nVerified manually on both mobile and desktop." `
    "task,frontend,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S41 $T

# --- Story 4.2 ---
Write-Host "`n-- Story 4.2 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 4.2.1 — Build IndexedDB-backed write queue with UUID-tagged mutations" `
    "**Parent:** Issue 4.2" `
    "task,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S42 $T

$T = New-Issue "SUB-ISSUE 4.2.2 — Process queue on reconnect using idempotent endpoints" `
    "**Parent:** Issue 4.2`n`nQueue is drained in order; failed items are retried once then surfaced as errors." `
    "task,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S42 $T

$T = New-Issue "SUB-ISSUE 4.2.3 — Handle last-write-wins conflict resolution for simple flags and text fields" `
    "**Parent:** Issue 4.2" `
    "task,offline,backend" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S42 $T

$T = New-Issue "SUB-ISSUE 4.2.4 — Build conflict warning UI for irreconcilable edits" `
    "**Parent:** Issue 4.2" `
    "task,frontend,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S42 $T

$T = New-Issue "SUB-ISSUE 4.2.5 — Write integration tests for offline-then-sync flow" `
    "**Parent:** Issue 4.2" `
    "task,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S42 $T

# --- Story 4.3 ---
Write-Host "`n-- Story 4.3 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 4.3.1 — Create PWA manifest.json" `
    "**Parent:** Issue 4.3`n`nFields: name, short name, icons, theme color, background color, display mode (standalone), start URL." `
    "task,infra,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S43 $T

$T = New-Issue "SUB-ISSUE 4.3.2 — Add install prompt trigger in the app UI" `
    "**Parent:** Issue 4.3" `
    "task,frontend,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S43 $T

$T = New-Issue "SUB-ISSUE 4.3.3 — Test installation flow on iOS Safari and Android Chrome" `
    "**Parent:** Issue 4.3" `
    "task,offline" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S43 $T

$T = New-Issue "SUB-ISSUE 4.3.4 — Verify standalone display mode renders correctly without browser chrome" `
    "**Parent:** Issue 4.3" `
    "task,offline,frontend" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S43 $T

# --- Story 4.4 ---
Write-Host "`n-- Story 4.4 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 4.4.1 — Build POST /api/backups/export endpoint" `
    "**Parent:** Issue 4.4`n`nDumps all MongoDB collections to a compressed archive (.tar.gz); returns a download link." `
    "task,backend,infra" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S44 $T

$T = New-Issue "SUB-ISSUE 4.4.2 — Include app configuration and env settings in the export" `
    "**Parent:** Issue 4.4`n`nExcludes secrets from the archive; documents how to re-supply secrets on restore." `
    "task,infra" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S44 $T

$T = New-Issue "SUB-ISSUE 4.4.3 — Build backup trigger button in admin UI with download link" `
    "**Parent:** Issue 4.4" `
    "task,frontend" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S44 $T

$T = New-Issue "SUB-ISSUE 4.4.4 — Write and document step-by-step restore procedure for new hardware" `
    "**Parent:** Issue 4.4" `
    "task,infra" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S44 $T

$T = New-Issue "SUB-ISSUE 4.4.5 — Set up scheduled nightly backup cron job" `
    "**Parent:** Issue 4.4`n`nWrites archive to a second local path; retains last N backups." `
    "task,infra" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S44 $T

$T = New-Issue "SUB-ISSUE 4.4.6 — Define backups collection schema for tracking backup history" `
    "**Parent:** Issue 4.4`n`nFields: createdAt, filename, sizeBytes, status." `
    "task,data-model" "jayanti-neu,mnichols08" $M4
Add-SubIssue $S44 $T

# --- Story 5.1 ---
Write-Host "`n-- Story 5.1 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 5.1.1 — Define notifications collection schema" `
    "**Parent:** Issue 5.1`n`nFields: type, profileId, taskInstanceId, scheduledFor, deliveredAt, dismissed." `
    "task,data-model" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S51 $T

$T = New-Issue "SUB-ISSUE 5.1.2 — Build in-app banner notification component" `
    "**Parent:** Issue 5.1" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S51 $T

$T = New-Issue "SUB-ISSUE 5.1.3 — Implement browser push notification support via Web Push API" `
    "**Parent:** Issue 5.1" `
    "task,backend,infra" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S51 $T

$T = New-Issue "SUB-ISSUE 5.1.4 — Build cron job for upcoming-due and overdue reminders" `
    "**Parent:** Issue 5.1" `
    "task,infra" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S51 $T

$T = New-Issue "SUB-ISSUE 5.1.5 — Build routine block start reminders with configurable lead time" `
    "**Parent:** Issue 5.1" `
    "task,infra" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S51 $T

$T = New-Issue "SUB-ISSUE 5.1.6 — Build tomorrow preview summary on evening dashboard" `
    "**Parent:** Issue 5.1" `
    "task,frontend,backend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S51 $T

# --- Story 5.2 ---
Write-Host "`n-- Story 5.2 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 5.2.1 — Build weekly task grid view (columns by day, rows by profile)" `
    "**Parent:** Issue 5.2" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S52 $T

$T = New-Issue "SUB-ISSUE 5.2.2 — Show task state colors in the weekly grid" `
    "**Parent:** Issue 5.2`n`nStates: upcoming, due, done, overdue — each with a distinct color." `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S52 $T

$T = New-Issue "SUB-ISSUE 5.2.3 — Overlay event blocks on the weekly grid" `
    "**Parent:** Issue 5.2" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S52 $T

$T = New-Issue "SUB-ISSUE 5.2.4 — Allow task rescheduling by editing due date from the weekly view" `
    "**Parent:** Issue 5.2" `
    "task,frontend,backend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S52 $T

# --- Story 5.3 ---
Write-Host "`n-- Story 5.3 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 5.3.1 — Define mealPlans collection schema" `
    "**Parent:** Issue 5.3`n`nFields: date, mealSlot, title, recipeNote, householdId, linkedListItemIds[]." `
    "task,data-model" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S53 $T

$T = New-Issue "SUB-ISSUE 5.3.2 — Build meal plan CRUD API" `
    "**Parent:** Issue 5.3" `
    "task,backend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S53 $T

$T = New-Issue "SUB-ISSUE 5.3.3 — Build weekly dinner planner UI grid (7 days x meal slots)" `
    "**Parent:** Issue 5.3" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S53 $T

$T = New-Issue "SUB-ISSUE 5.3.4 — Support linking meal plan entries to grocery list items" `
    "**Parent:** Issue 5.3" `
    "task,backend,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S53 $T

$T = New-Issue "SUB-ISSUE 5.3.5 — Show tonight's dinner on dashboard and wallboard views" `
    "**Parent:** Issue 5.3" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S53 $T

# --- Story 5.4 ---
Write-Host "`n-- Story 5.4 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 5.4.1 — Build streak calculation from completionLogs" `
    "**Parent:** Issue 5.4`n`nPer-profile, per-task-template; exposed via GET /api/profiles/:id/streaks." `
    "task,backend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S54 $T

$T = New-Issue "SUB-ISSUE 5.4.2 — Display streak count on task detail and profile views" `
    "**Parent:** Issue 5.4" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S54 $T

$T = New-Issue "SUB-ISSUE 5.4.3 — Build weekly completion summary card on the dashboard" `
    "**Parent:** Issue 5.4" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S54 $T

$T = New-Issue "SUB-ISSUE 5.4.4 — Build history view with calendar heat-map or list of completions" `
    "**Parent:** Issue 5.4" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S54 $T

# --- Story 5.5 ---
Write-Host "`n-- Story 5.5 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 5.5.1 — Build /wallboard route with no navigation chrome or admin controls" `
    "**Parent:** Issue 5.5" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S55 $T

$T = New-Issue "SUB-ISSUE 5.5.2 — Populate wallboard sections" `
    "**Parent:** Issue 5.5`n`nSections: today's events, tonight's dinner, due tasks by profile, unclaimed pool tasks, grocery alerts." `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S55 $T

$T = New-Issue "SUB-ISSUE 5.5.3 — Apply large type, high contrast, and generous spacing for across-the-room readability" `
    "**Parent:** Issue 5.5" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S55 $T

$T = New-Issue "SUB-ISSUE 5.5.4 — Build auto-refresh via SSE or polling to keep display live" `
    "**Parent:** Issue 5.5" `
    "task,frontend,realtime" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S55 $T

# --- Story 5.6 ---
Write-Host "`n-- Story 5.6 sub-issues --" -ForegroundColor Yellow
$T = New-Issue "SUB-ISSUE 5.6.1 — Define syncSources collection schema" `
    "**Parent:** Issue 5.6`n`nFields: provider, feedUrl, lastSyncedAt, status, profileId, householdId." `
    "task,data-model" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S56 $T

$T = New-Issue "SUB-ISSUE 5.6.2 — Build iCal/CalDAV read-only sync adapter" `
    "**Parent:** Issue 5.6" `
    "task,backend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S56 $T

$T = New-Issue "SUB-ISSUE 5.6.3 — Build cron job to refresh sync sources on a configurable interval" `
    "**Parent:** Issue 5.6" `
    "task,infra" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S56 $T

$T = New-Issue "SUB-ISSUE 5.6.4 — Build sync source configuration form in admin settings" `
    "**Parent:** Issue 5.6" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S56 $T

$T = New-Issue "SUB-ISSUE 5.6.5 — Show synced events as read-only in calendar view with source badge" `
    "**Parent:** Issue 5.6" `
    "task,frontend" "jayanti-neu,mnichols08" $M5
Add-SubIssue $S56 $T

# =============================================================================
# STEP 5 — Verification
# =============================================================================
Write-Host "`n=== Step 5: Verification ===" -ForegroundColor Cyan

Write-Host "`nMilestones:" -ForegroundColor Yellow
gh api repos/$REPO/milestones --jq '.[] | "\(.number)  \(.title)  (\(.open_issues) open issues)"'

Write-Host "`nUser story issues:" -ForegroundColor Yellow
gh issue list --repo $REPO --label "user-story" --json number,title,milestone `
    --jq '.[] | "#\(.number) [\(.milestone.title // "no milestone")] \(.title)"' | Sort-Object

Write-Host "`nTask sub-issues (first 20):" -ForegroundColor Yellow
gh issue list --repo $REPO --label "task" --json number,title --jq '.[] | "#\(.number) \(.title)"' `
    --limit 20 | Sort-Object

Write-Host "`n=== Done! ===" -ForegroundColor Green
Write-Host "To run this script:"
Write-Host "  .\gh-issues.ps1 -Repo `"your-github-username/household-partners`""Write-Host "  .\gh-issues.ps1 -Repo `"your-github-username/household-partners`" -DryRun   # preview only"