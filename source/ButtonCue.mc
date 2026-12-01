import Toybox.Graphics;
import Toybox.Lang;

// Positions follow the 955 bezel: UP is at nine o'clock; DOWN and BACK sit lower.
function buttonCue(dc as Graphics.Dc, button as Symbol, icon as Symbol) as Void {
    var x = button == :up ? 13 : (button == :down ? 29 : 230);
    var y = button == :up ? 130 : (button == :enter ? 72 : 190);
    dc.setPenWidth(2);
    if (icon == :menu) {
        dc.drawLine(x-4,y-4,x+4,y-4);
        dc.drawLine(x-4,y,x+4,y);
        dc.drawLine(x-4,y+4,x+4,y+4);
    } else if (icon == :check) {
        dc.drawLine(x-5,y,x-2,y+4); dc.drawLine(x-2,y+4,x+5,y-4);
    } else if (icon == :cancel) {
        dc.drawLine(x-4,y-4,x+4,y+4); dc.drawLine(x+4,y-4,x-4,y+4);
    } else if (icon == :plus || icon == :minus) {
        dc.drawLine(x-4,y,x+4,y);
        if (icon == :plus) { dc.drawLine(x,y-4,x,y+4); }
    } else if (icon == :play || icon == :skip) {
        dc.fillPolygon([[x-4,y-5],[x+3,y],[x-4,y+5]]);
        if (icon == :skip) { dc.drawLine(x+5,y-5,x+5,y+5); }
    } else {
        dc.drawLine(x-5,y-3,x+1,y-3); dc.drawLine(x+1,y-3,x+4,y);
        dc.drawLine(x+4,y,x+4,y+4); dc.drawLine(x+4,y+4,x-1,y+4);
        dc.drawLine(x-5,y-3,x-2,y-6); dc.drawLine(x-5,y-3,x-2,y);
    }
    dc.setPenWidth(1);
}
