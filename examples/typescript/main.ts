let x: number;
let dx: number;

function _init(): void {
    x = 8;
    dx = 2;
}

function _update(): void {
    x += dx;
    if (x >= 120 || x <= 8) {
        dx = -dx;
    }
}

function _draw(): void {
    cls(1);
    circfill(x, 64, 3, 10);
}
