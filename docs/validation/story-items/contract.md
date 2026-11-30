# Physical story items

Profile: prop. Reuse the user's bullet, Holy Water vessel, cross, Jester Eye and Toilet Paper GLBs.
The canonical display is centered, upright (+Y), with the decorated front +Z.
Fit inside 0.75 x 1.08 display units; preserve proportions and source materials.
References: the supplied three GLBs define silhouette/materials; Card3D defines
preview footprint; UpgradeWallCollection defines spacing; RitualShrine defines
socket contact and drag range; Journal3D defines paper clearance.

No blocking collision or navigation change. One disabled primitive selection box
per object. Target budget per model: 40 nodes, 16 meshes, 12 surfaces, 12000
triangles, 4 materials, no lights/particles. Existing imported cross child
nonuniform scales are intentional and preserved.

Verify four isolated angles, three acquisition turntables, upgrade wall/detail,
journal entry/gallery, real shrine drag/cancel/occupied placement/reload and
surface contact. Cross/bullet lie face up; water vessel stands on its base.
Preserve collection IDs, ownership, discovery, unique rewards and saved sockets.
Interface/construction seams and route/nav probes: not applicable to supplied
small decorative models. Compare object structure with the replaced Card3D;
record shrine rendering cost using the existing integration test.

Material finish: Silver Bullet roughness 0.10; water surface roughness 0.035,
with subtle teal emission (0.20, 0.65, 0.50), energy multiplier 0.65. All other
surfaces retain source roughness with a 0.22 minimum for indoor readability.
Original colors/textures/geometry remain in the supplied GLBs; overrides are
saved separately and referenced by small wrapper scenes.

Validation: 88 object checks; 60 real ritual checks (including drag cancellation,
occupied sockets, saved slots, shotgun pickup/reload); 21 existing wall checks;
25 prisoner-trade checks; 89 boiler/Jester checks; 95 pump-control checks. All
passed in isolated local profiles with Dummy audio, including rendered flows.
Five prop contracts passed. No live Steam session or exported-build test.
One ObjectDB exit warning remains in the small object-preview fixture; the
actual ritual, prisoner, pump and boiler integration runs exited without errors.

Views reviewed: four model elevations, acquisitions, wall/detail, journal
articles/gallery, selection tray and real ritual placement. The vessel stands
upright on its socket; cross/bullet lie face up with 0.008 surface clearance.
Construction seams, traversal and navigation are not changed.
