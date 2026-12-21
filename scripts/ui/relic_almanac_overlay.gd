extends CanvasLayer
class_name RelicAlmanacOverlay




static func open(parent: Node, target_layer: int = 60) -> CanvasLayer:
	return ItemAlmanacOverlay.open(parent, target_layer, "relic")
