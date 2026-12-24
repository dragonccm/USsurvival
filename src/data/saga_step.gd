class_name SagaStep
extends Resource
## Một khúc của saga: lời để hiện và số lượng cần. Điều kiện xong nằm ở Saga, theo id.

@export var id: StringName
@export var chapter: String ## dòng nhỏ trên tên khúc
@export var title: String
@export_multiline var verse: String ## đọc lúc khúc mở ra
@export var task: String ## một câu trong khung nhiệm vụ
@export_multiline var whisper: String ## völva nói khi người chơi quay lại hỏi giữa khúc này
@export var gift: String ## phần thưởng khi xong khúc, hiện trên thẻ của khúc sau
@export var needs: Dictionary[StringName, int] = {} ## tên phần việc -> số cần
