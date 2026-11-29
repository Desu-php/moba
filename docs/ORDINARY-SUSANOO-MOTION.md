# Ordinary Susanoo animation

Form 2 now uses a 0.20 mesh scale (previously 0.15) and a 5.8-stud visual origin. Geometry and joint pivots share `SusanooVisualConfig`, keeping shoulders, elbows and head aligned at the new size. Sasuke remains visible inside the ordinary form.

The upper body breathes at rest, counter-swings its arms while moving, leans into movement and counterbalances turns with the head. Airborne movement uses a separate arm pose. Damage gives the torso and head a brief recoil.

Basic attacks alternate arms with windup, forward contact, follow-through and recovery. They use the actual replicated attack/hit times. Both hands reach about five studs forward at contact. Enton bow poses blend from the current pose and back. This changes cosmetic movement only; damage, attack timing, collision and movement speed remain unchanged. Complete Susanoo retains its previous scale and sword attack.

Validation: `SusanooMotion.spec.luau` covers continuity, alternating arms, breathing, movement, turns and recovery (1,616 checks). `ordinary-susanoo-motion.client.luau` observes live movement, M1 contacts, Enton and Sasuke visibility. Studio visual review covers idle and forward attack poses.
