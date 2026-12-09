let x: number;
let dx: number;

function _init(): void {
    x = 8;
    dx = 2;
}

function _update(): void {
    x += dx;
    if (Math.abs(x - 64) >= 56) {
        dx = -dx;
    }
}

function _draw(): void {
    cls(palette.dark_blue);
    circfill(x, 64, 3, palette.yellow);
}
