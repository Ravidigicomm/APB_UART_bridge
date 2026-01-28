module baudtick_generator (
    input  wire        sysclk,
    input  wire        rstn,
    input  wire [19:0] BAUDDIV,
    output reg         BAUDTICK
);

    reg [19:0] count;
    reg [19:0] period;

    always @(posedge sysclk) begin
        if (!rstn) begin
            //period   <= 20'd0;
            count    <= 20'd0;
            BAUDTICK <= 1'b0;
        end
        else begin
            BAUDTICK <= 1'b0;

            // Load period only when starting or reloading
            if (count == 20'd0) begin
                //period <= ((BAUDDIV >> 4) - 1'b1);

                if ((BAUDDIV >> 4) != 0) begin
                    count <= ((BAUDDIV >> 4) - 1'b1);  // preload
                end
                else begin
                    count <= 20'd0;
                end
            end
            else if (count == 20'd1) begin
                count    <= 20'd0;
                BAUDTICK <= 1'b1;  // tick AFTER full period
            end
            else begin
                count <= count - 1'b1;
            end
        end
    end

endmodule
