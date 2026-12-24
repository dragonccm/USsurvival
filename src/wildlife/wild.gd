class_name Wild
## Phe của thú và quan hệ với phe khác. Combat.hostile coi mọi phe khác tên là địch, nên rìu và phép đều trúng thú.

const PREY := &"wildlife"
const WOLVES := &"wolves"


static func is_animal(node: Node3D) -> bool:
	return node.faction == PREY or node.faction == WOLVES
