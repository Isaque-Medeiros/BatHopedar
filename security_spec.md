# Security Specification — BATFASTDB4 Analyst Sync

## 1. Data Invariants

1. **Analyst Slots (`/analysts/{analystId}`)**:
   - Only fixed IDs `isaque`, `guilherme`, `vinicius`, and `davi` may exist.
   - `analystName` must strictly match the corresponding document ID (`Isaque`, `Guilherme`, `Vinicius`, `Davi`).
   - `rawRow` must be a `string` with length between `0` and `4000`.
   - `updatedByUid` must always equal `request.auth.uid`.
   - `updatedAt` must always equal `request.time` (server timestamp).
   - No extra/shadow fields permitted.
   - Only verified admin (`medeirosisaque765@gmail.com`) or verified users listed in `/allowedUsers/{email}` may **create or update**; only admin may **delete**.
   - `get` and `list` on the 4 fixed slots are readable without login so fresh client notebooks can copy lines quickly; `/allowedUsers` remains strictly private.

2. **Allowed Users (`/allowedUsers/{emailKey}`)**:
   - `emailKey` must be a lowercase valid email matching `data.email`.
   - Only the verified admin (`medeirosisaque765@gmail.com`) may `get`, `list`, `create`, `update`, or `delete`.
   - `addedByUid` must equal `request.auth.uid` and `createdAt` must equal `request.time`.

3. **Default Deny**:
   - Any other collection or document path is denied by default (`allow read, write: if false;`).

## 2. The "Dirty Dozen" Attack Payloads

1. Unauthenticated `get` on `/analysts/isaque` → **DENIED**
2. Unverified email spoof (`email == 'medeirosisaque765@gmail.com'`, `email_verified == false`) → **DENIED**
3. Authenticated non-team user `get` or `list` on `/analysts` → **DENIED**
4. Invalid analyst ID poisoning (`/analysts/../../etc` or `/analysts/hacker`) → **DENIED**
5. Shadow/ghost field injection (`{ analystName: 'Isaque', rawRow: 'x', updatedByUid: uid, updatedAt: now, isAdmin: true }`) → **DENIED**
6. Identity spoofing (`updatedByUid: 'other-user-uid'`) → **DENIED**
7. Mismatched `analystName` (`docId: 'isaque'`, `analystName: 'Davi'`) → **DENIED**
8. Oversized payload (`rawRow` with 5000 chars > 4000 max) → **DENIED**
9. Fake client timestamp (`updatedAt: '2020-01-01'`) → **DENIED**
10. Non-admin team member trying to add themselves or others to `/allowedUsers` → **DENIED**
11. `allowedUsers` doc ID mismatch (`docId: 'a@b.com'`, `email: 'c@d.com'`) → **DENIED**
12. `delete` on `/analysts/isaque` by team member → **DENIED**
