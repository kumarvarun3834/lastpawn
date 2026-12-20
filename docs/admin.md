# LastPawn Admin Panel & `admin/{uid}` Registry

Guide for bootstrapping, securing, and using the **LastPawn** Admin Panel and Firestore `admin/{uid}` registry with active status toggles and granular permissions.

---

## 1. Firestore Schema (`admin/{uid}`)

- **Collection:** `admin`
- **Document ID:** Firebase Auth `uid` / UUID of the admin user (hardcoded in DB)
- **Fields** *(all optional for backward compatibility with minimal docs)*:

| Field | Type | Default if omitted | Constraints | Description |
| :--- | :--- | :--- | :--- | :--- |
| `name` | `string` | `"Admin"` (UI display) | 1–80 chars | Display name shown in the Admin Panel registry |
| `active` | `bool` | `true` | Boolean | Active admin toggle. Setting `false` immediately revokes Admin Panel access & all admin rule checks without deleting the doc |
| `permissions` | `list<string>` | `[]` (no permissions) | Max 30 items, allowed keys only | Granular permission keys granted to this admin (`["*"]` grants full access) |

Example documents:
```json
// Bootstrap / full-access admin
{
  "name": "Varun",
  "active": true,
  "permissions": ["*"]
}

// Scoped ops/monitoring admin
{
  "name": "Ops Monitor",
  "active": true,
  "permissions": ["panel.view", "backends.read"]
}

// Temporarily deactivated admin (access revoked while retaining record)
{
  "name": "Former Moderator",
  "active": false,
  "permissions": ["panel.view", "users.read", "matches.read"]
}
```

---

## 2. Permissions Catalog

### Phase 1 — Implemented & Enforced (`firestore.rules` + UI)

| Key | Label | Grants |
| :--- | :--- | :--- |
| `*` | Full Access (`*`) | Wildcard access to all current and future permissions (including granting `*` or `permissions.manage`) |
| `panel.view` | Open Admin Panel | Access to open the Admin Panel overview |
| `admins.read` | View Admin Registry | Read `admin` collection (`get` / `list`), Registry tab, and Admins count |
| `admins.write` | Register & Rename Admins | Create new `admin/{uid}` docs and edit `name` |
| `admins.toggle` | Toggle Active Status | Flip `active` (`true` / `false`) on other admins (cannot deactivate self) |
| `admins.delete` | Remove Admins | Delete other `admin/{uid}` docs (cannot delete self) |
| `permissions.manage` | Manage Permissions | Edit `permissions` on other non-wildcard admins (cannot grant `*` or `permissions.manage` unless caller has `*`) |
| `backends.read` | View Backend Health | Probe and view the 3-tier backend health monitor (Fly.io, Railway, Render) |
| `users.read` | View Users List | View registered `users` list and Users count |
| `matches.read` | View Recent Matches | View recent `matches`, `users/{uid}/matches`, and Matches count |

### Phase 2 — Planned (Not Yet Enforced)

Reserve these keys for future backend/admin features before adding them to `allowedAdminPermissions()` in [`firestore.rules`](../firestore.rules):
- `users.ban` / `users.edit` — suspend accounts or moderate profile metadata
- `stats.adjust` — audited Elo/stats corrections via backend Admin SDK
- `matches.delete` / `matches.void` — void corrupted or abusive match records
- `backends.control` — restart/drain rooms or switch active backend tier via signed backend endpoint
- `audit.read` — inspect immutable admin action audit logs

### Role Presets (UI Shortcuts)

Presets fill the `permissions` list with common bundles inside the Register / Edit dialogs:

| Preset | Permissions |
| :--- | :--- |
| **Full Access** *(wildcard `*` callers only)* | `["*"]` |
| **Admin Manager** | `panel.view`, `admins.read`, `admins.write`, `admins.toggle`, `admins.delete`, `backends.read` |
| **Ops** | `panel.view`, `backends.read` |
| **Moderator** | `panel.view`, `users.read`, `matches.read` |
| **Viewer** | `panel.view`, `admins.read`, `backends.read`, `users.read`, `matches.read` |

---

## 3. Bootstrapping the First Admin

Non-admins cannot create documents under `admin/`. Add the first admin directly in Firebase Console:

1. Open **Firebase Console → `lastpawn` → Authentication → Users** and copy the account's **User UID**.
2. Open **Firestore Database** (`(default)`, `STANDARD` / Native mode).
3. Start/open collection **`admin`**.
4. Create a document with **Document ID** = `<YOUR_AUTH_UID>`.
5. Add fields:
   - `name` (`string`): e.g. `"Varun"`
   - `active` (`boolean`): `true`
   - `permissions` (`array` of `string`): `["*"]`
6. Deploy security rules (see Section 5).
7. Sign in with that account in LastPawn and open **Settings → Admin Panel**.

---

## 4. Security Rules (`firestore.rules`)

Defined in [`firestore.rules`](../firestore.rules):

- **`isActiveAdmin()`**: authenticated, `admin/{uid}` exists, and `data.get('active', true) == true`.
- **`hasPermission(perm)`**: `isActiveAdmin()` and `permissions` list contains `'*'` or `perm`.
- **`get /admin/{adminUid}`**: allowed for the owner (so a signed-in user can check their own doc, including seeing a **Deactivated** notice) or any admin with `admins.read`.
- **`list /admin/{adminUid}`**: requires `admins.read`.
- **`create /admin/{adminUid}`**: requires `admins.write`; validates `name`, `active`, `permissions` allowlist; non-empty `permissions` additionally require `permissions.manage` (and `*` / `permissions.manage` require caller `*`).
- **`update /admin/{adminUid}`**: per-field authorization checks:
  - Editing `name` requires `admins.write`.
  - Editing `active` requires `admins.toggle` and forbids setting `active: false` on yourself.
  - Editing `permissions` requires `permissions.manage`, forbids granting `*` or `permissions.manage` unless caller has `*`, and forbids non-wildcard admins from editing their own permissions.
  - Non-wildcard admins cannot modify a wildcard (`*`) admin document.
- **`delete /admin/{adminUid}`**: requires `admins.delete`, `adminUid != request.auth.uid`, and blocks non-wildcard admins from deleting wildcard admins.
- **`users/{userId}/matches/{matchId}`**: readable by owner or admins with `matches.read`.

> **Note:** These rules are a prototype starting point — review and verify them before broadly launching your app.

---

## 5. Deploying Rules

```powershell
# Dry-run syntax validation
npx -y firebase-tools@latest deploy --only firestore:rules --dry-run --project lastpawn

# Deploy to Firebase project `lastpawn`
npx -y firebase-tools@latest deploy --only firestore:rules --project lastpawn
```

---

## 6. App Integration

| File | Responsibility |
| :--- | :--- |
| [`lib/core/services/firebase_helper.dart`](../lib/core/services/firebase_helper.dart) | `AdminPermissions` keys/labels/presets, `streamAdminDoc`, `streamIsActiveAdmin`, `streamIsAdmin` (alias), `extractAdminPermissions`, `hasAdminPermission`, `streamAdmins`, `registerAdmin`, `updateAdmin` (sends only changed fields), `setAdminActive`, `removeAdmin`, `streamAllUsers`, `streamRecentMatches` |
| [`lib/screens/admin/admin_panel_screen.dart`](../lib/screens/admin/admin_panel_screen.dart) | Access- & active-guarded 3-tab Admin Panel (**Overview**, **Registry**, **Activity**) with `ACTIVE`/`INACTIVE` badges, `Switch` toggle, permission chips, presets, and per-permission gating |
| [`lib/screens/settings/settings_screen.dart`](../lib/screens/settings/settings_screen.dart) | Conditional **Admin Panel** entry card shown only when `streamIsActiveAdmin(user.uid)` emits `true` |

### Admin Panel Tabs
1. **Overview**
   - Own admin card (`admin/{uid}`, `ACTIVE` badge, assigned permission chips, tap to copy UID)
   - Info banner if no permissions are assigned yet
   - Live collection counts (only cards allowed by `admins.read`, `users.read`, `matches.read`)
   - Live **3-tier backend health monitor** (only when `backends.read` is granted)
2. **Registry** *(requires `admins.read`)*
   - Lists every `admin/{uid}` doc (sorted client-side so docs without `name` are never skipped)
   - `ACTIVE`/`INACTIVE` status badge + **`Switch` toggle** (enabled with `admins.toggle`, disabled for self and wildcard admins unless caller has `*`)
   - Permission chips (`FULL (*)` or up to 3 keys + `+N more`)
   - **Register Admin** FAB (`admins.write`), **Edit Admin** (per-field enabled by `admins.write` / `admins.toggle` / `permissions.manage`), **Copy UID**, and **Remove Admin** (`admins.delete`, blocked for self)
3. **Activity** *(requires `users.read` or `matches.read`)*
   - Recent `users` (tap to copy UID; quick-register shield button requires `admins.write`)
   - Recent `matches` (players, winner, reason, move count, time control)

---

## 7. Troubleshooting

| Issue | Likely Cause | Fix |
| :--- | :--- | :--- |
| **Admin Panel** card not visible in Settings | Signed in anonymously, wrong account, missing `admin/{uid}` doc, or `active: false` | Sign in with the registered account and verify `admin/<UID>` exists with `active` omitted or `true`. |
| **ADMIN DEACTIVATED** screen | `admin/{uid}.active` is `false` | Ask another active admin with `admins.toggle` (or update in Firebase Console) to set `active: true`. |
| **Access Restricted** screen | `firestore.rules` not deployed yet or UID mismatch | Copy the UID shown on screen, verify `admin/<UID>` exists, and deploy `firestore.rules`. |
| **No permissions assigned yet** banner | `permissions` field is missing or `[]` | Add desired keys (or `["*"]` for bootstrap admin) under `admin/<UID>` in Firestore. |
| Permission denied toggling `active` or editing `permissions` | Missing `admins.toggle` / `permissions.manage`, targeting self, or targeting a wildcard (`*`) admin | Verify caller permissions; non-wildcard admins cannot modify `*` admins, grant `*` / `permissions.manage`, or edit their own permissions. |
| Empty `admin/{uid}` doc missing from list | Query used `orderBy('name')` | Keep `streamAdmins()` without `orderBy('name')` (sorting is done client-side). |
