# The puppet bear

Source parts for the Pal, cut from `../gemini-bow-sheet.png` (mirrored to face left):

- `legs.png`: the lower legs, the same in every pose.
- `upper-1.png` ... `upper-5.png`: the body above the knees, from a slight bow to the deepest bow, all
  placed on the same legs.

`morph.swift` renders the 40 frames in `Resources/Bear` (`upper-00` ... `upper-39`): the head moves at an
even pace along one curve through the drawings' head positions, each drawing is bent at the knees to put
its head on the curve, and between two drawings the frames are optical-flow morphs (Apple Vision).
The head positions and the curve are the same in `Sources/PosturePal/PalFigure.swift`; change both together.

    swiftc -O art/puppet/morph.swift -o /tmp/morph && /tmp/morph art/puppet Resources/Bear 40
