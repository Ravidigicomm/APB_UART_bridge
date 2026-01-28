module uart_rx(input rx_enable,
               input RXD,
               input baud_clk,
               input rx_rstn,
               output reg [7:0] data_out,
               output reg winc_fifo,
               input  wfull_fifo
               //output reg rx_overrun
    );
localparam     IDLE             =3'D0,  
               START            =3'D1,
               SHIFT_LOAD       =3'd2,
               STOP             =3'D3;
                   
reg [7:0] data_in;
reg [3:0] bit_count;
reg [3:0] count;
reg [2:0] state;

reg sync1, RXD_SYNCED;



always @(posedge baud_clk or negedge rx_rstn)
begin
    if(!rx_rstn)
        {RXD_SYNCED,sync1}<={1'b1,1'b1}; 
    else
        {RXD_SYNCED,sync1}<={sync1,RXD};
end
wire start_edge = ~sync1 & RXD_SYNCED;

always @(posedge baud_clk or negedge rx_rstn)

begin
    winc_fifo <= 1'b0;

    if(!rx_rstn)
        begin
            data_in<=8'd0;
            data_out<=8'd0;
            state<=IDLE;
            count<=4'd0;
            bit_count<=4'd0;
            winc_fifo<=1'b0;
        end
    else if (!rx_enable && state == IDLE) begin
            state <= IDLE;
            count <= 4'd0;
            bit_count <= 4'd0;
        end
    
    else
        begin
            case(state)
                IDLE:
                    begin
                        if (rx_enable && start_edge)
                            begin
                                state<=START;
                                count<=4'd0;
                                data_in <= 8'd0;  
                                bit_count <= 4'd0;
                                winc_fifo<=1'b0;
                            end
                        else
                            begin
                                state<=IDLE;
                                count <= 0;
                                bit_count <= 0;
                            end
                    end
                START: 
                    begin
                        if(!RXD_SYNCED)
                            begin
                                if(count==4'd7)
                                    begin
                                        state<=SHIFT_LOAD;
                                        count<=4'd0;
                                    end
                                else
                                    count<=count+4'd1;          
                            end
                        else
                            begin
                                state<=IDLE;
                                count <= 0;
                            end    
                    end
                 
                SHIFT_LOAD:
                    begin
                        if(count==4'd15)
                            begin
                                data_in  <={RXD_SYNCED ,data_in[7:1]};
                                bit_count<=bit_count+4'd1;
                                count<=4'd0;
                                    if(bit_count==4'd7)
                                        begin
                                        //data_in  <={RXD_SYNCED ,data_in[7:1]};
                                        state<=STOP;
                                        bit_count<=4'd0;
                                        count<=4'd0;
                                        end
                                    else
                                        state<=SHIFT_LOAD;    
                            end
                        else
                            count<=count+4'd1;    
                    end
               
                STOP:
                    begin
                        if (count == 4'd15) begin
                            if (RXD_SYNCED) begin
                                // Valid STOP bit
                                if (!wfull_fifo) begin
                                    data_out  <= data_in;
                                    winc_fifo <= 1'b1;
                                end
                                // else: FIFO full ? overrun (flag elsewhere)
                            end
                            // else: framing error (STOP bit low ? discard byte)
                    
                            state <= IDLE;
                            count <= 4'd0;
                        end
                        else begin
                            count <= count + 4'd1;
                        end
                    end
    
            endcase
        end    
end
    
endmodule
