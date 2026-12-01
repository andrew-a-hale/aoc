package d1vis

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

WINDOW_SIZE_X :: 640
WINDOW_SIZE_Y :: 480
FONT_SIZE :: 20
BOX_SIZE :: 80
PADDING :: 5
MAX_ENTITIES :: 2500
SPAWN_POS_X :: WINDOW_SIZE_X - BOX_SIZE - PADDING
SPAWN_POS_Y :: (WINDOW_SIZE_Y - BOX_SIZE) / 2
SPEED :: 3

EntityType :: enum {
	None,
	Number,
}

EntityData :: struct {
	raw:    cstring,
	number: int,
}

Entity :: struct {
	id:    i32,
	type:  EntityType,
	pos:   [2]i32,
	data:  EntityData,
	order: i32,
	speed: i32,
}

Entities :: [MAX_ENTITIES]Entity
Game :: struct {
	entities:  Entities,
	product:   int,
	top_3:     [3]int,
	data:      map[int]int,
	remaining: i32,
	ff:        bool,
}

next_free :: proc(game: ^Game) -> i32 {
	for i in 1 ..< MAX_ENTITIES {
		if game.entities[i].type == EntityType.None {
			return i32(i)
		}
	}

	return 0
}

create_number_entity :: proc(game: ^Game, raw: cstring, n: int, i: i32) {
	id := next_free(game)
	number_entity := Entity {
		id = id,
		type = EntityType.Number,
		pos = {SPAWN_POS_X + i * (BOX_SIZE + PADDING), SPAWN_POS_Y},
		data = EntityData{raw = raw, number = n},
		order = i,
		speed = SPEED,
	}

	game.entities[id] = number_entity
}

load_file :: proc(game: ^Game, file: string) {
	data, err := os.read_entire_file(file, context.allocator)
	if err != nil {
		return
	}
	defer delete(data, context.allocator)

	it := string(data)
	i: i32 = 0
	for line in strings.split_lines_iterator(&it) {
		if len(line) > 0 {
			n, _ := strconv.parse_int(line)
			create_number_entity(game, strings.clone_to_cstring(line), n, i)
			i += 1
		}
	}

	game.product = 1
	game.remaining = i
}

calculate_top_3_and_product :: proc(data: map[int]int) -> (top_3: [3]int, product: int) {
	entries, err := slice.map_entries(data)
	defer delete(entries)
	_ = err

	slice.sort_by(entries, proc(a, b: slice.Map_Entry(int, int)) -> bool {
		if a.value != b.value {
			return a.value > b.value
		}
		return a.key < b.key
	})

	product = 1
	for i in 0 ..< min(3, len(entries)) {
		top_3[i] = entries[i].key
		product *= entries[i].key
	}

	return
}

update :: proc(game: ^Game) {
	for &entity in game.entities {
		switch entity.type {
		case .Number:
			if game.ff {
				entity.pos.x -= entity.speed * 100
			} else {
				entity.pos.x -= entity.speed
			}
			if entity.pos.x < -BOX_SIZE {
				game.data[entity.data.number] = game.data[entity.data.number] + 1
				game.top_3, game.product = calculate_top_3_and_product(game.data)
				game.remaining -= 1
				entity.type = .None
			}
		case .None:
		}
	}
}

render_number :: proc(entity: Entity) {
	pos_x := entity.pos.x
	pos_y := entity.pos.y
	rl.DrawRectangle(pos_x, pos_y, BOX_SIZE, BOX_SIZE, rl.RED)
	buf: [4]byte
	result := strings.clone_to_cstring(strconv.write_int(buf[:], i64(entity.data.number), 10))
	size := rl.MeasureText(result, FONT_SIZE)
	rl.DrawText(
		result,
		pos_x + (BOX_SIZE - size) / 2,
		pos_y + (BOX_SIZE - FONT_SIZE) / 2,
		FONT_SIZE,
		rl.WHITE,
	)
}

render_status :: proc(game: ^Game) {
	top_3_str := fmt.ctprintf("Top 3: %d %d %d", game.top_3.x, game.top_3.y, game.top_3.z)
	rl.DrawText(top_3_str, PADDING, PADDING, FONT_SIZE, rl.RAYWHITE)

	product_str := fmt.ctprintf("Product: %d", game.product)
	rl.DrawText(product_str, PADDING, FONT_SIZE + 2 * PADDING, FONT_SIZE, rl.RAYWHITE)

	remaining_str := fmt.ctprintf("Remaining: %d", game.remaining)
	size := rl.MeasureText(remaining_str, FONT_SIZE)
	rl.DrawText(remaining_str, WINDOW_SIZE_X - PADDING - size, PADDING, FONT_SIZE, rl.RAYWHITE)

	if game.ff {
		ff_str := fmt.ctprint("Fast Forward!")
		size := rl.MeasureText(ff_str, FONT_SIZE)
		rl.DrawText(ff_str, (WINDOW_SIZE_X - size) / 2, 300, FONT_SIZE, rl.RAYWHITE)
	}
}

render :: proc(game: ^Game) {
	for entity in game.entities {
		switch entity.type {
		case .Number:
			render_number(entity)
		case .None:
		}
	}

	render_status(game)
}

main :: proc() {
	rl.InitWindow(640, 480, "Day 1")
	rl.SetTargetFPS(60)
	defer rl.CloseWindow()

	game := Game{}
	load_file(&game, "input.txt")

	for !rl.WindowShouldClose() {
		rl.BeginDrawing()
		rl.ClearBackground(rl.BLACK)
		defer rl.EndDrawing()

		if rl.IsKeyDown(rl.KeyboardKey.SPACE) {
			game.ff = true
		} else {
			game.ff = false
		}

		update(&game)
		render(&game)
	}
}
