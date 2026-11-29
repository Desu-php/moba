# Clone siege and stationary Chidori Nagashi

Implemented at the user's request on 6 November 2026.

- Naruto's combat clones acquire nearby damageable enemy towers when no fighter
  target is available. Existing search radius, owner leash, visibility, formation,
  ordinary attack damage and two-second attack cooldown remain in effect.
- An explicit `E → X` command can target a registered, living, damageable tower.
  Commands resolve against both fighter and structure registries. Gamakichi shares
  this command and now resolves the selected tower as well.
- Allied, destroyed and protected towers are excluded. Fighter targets preempt
  automatic siege. Hold and Follow keep their existing stop/recall behavior.
- Tower attacks use ordinary clone attacks. Prepared Rasengan payloads cannot
  damage or displace structures and are not consumed by siege hits.
- Chidori Nagashi owns a four-second server cast movement lock: zero walking and
  jumping, disabled automatic rotation, server network ownership, and zero lateral
  velocity. Other techniques/basic attacks cannot bypass the active cast gate.
- Mode exit preserves the lock while the discharge remains active. Expiry restores
  current movement stats, jump settings and rotation. Death/reset removes the lock
  and the Nagashi stat layer. Existing damage, push and defenses are unchanged.

Validation: targeted domain suites and complete source type analysis passed;
35 integration checks passed in Studio.
`tests/clones-towers-nagashi-runtime.server.luau` is an isolated Studio integration
fixture covering real summon navigation/damage and real movement ownership,
including target protection, commands, payload retention, a speed-stat change,
overlapping short stun, mode exit, death and respawn. Test scripts are not included
in either release project.
