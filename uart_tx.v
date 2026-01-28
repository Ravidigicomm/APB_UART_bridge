module uart_tx(input baud_clk,
               input TX_rstn,
               input TX_enable,
               input TX_interrupt_enable,
               input TX_overrun_interrupt_enable,
               input High_speed_test_mode_for_TX,
               output reg TXD,
               input [7:0] rdata_fifo,
               input rempty_fifo,
               output reg rinc_fifo               
               );
localparam IDLE             =3'D0,  
           LOAD             =3'd1,  
           SHIFT            =3'D2,  
           WAIT             =3'd3,
           LOAD_NEXT        =3'D4;               
reg [2:0]   state;
reg [9:0]   packet;
reg [3:0]   count;
reg [3:0]   bit_count;
         
always @(posedge baud_clk or negedge TX_rstn)
    begin
        if(!TX_rstn)
            begin
                packet<=10'd0;
                state<=IDLE;
                count<=4'd0;
                bit_count<=4'd0;
                rinc_fifo<=1'b0;
                TXD <= 1'b1;
            end
        else
            begin
                rinc_fifo <= 1'b0;
                case(state)
                    IDLE:
                        begin
                            TXD <= 1'b1;
                            if (TX_enable && !rempty_fifo)
                                begin
                                    rinc_fifo <= 1'b1;
                                    state<=LOAD;
                                    bit_count<=4'd0;
                                end
                            else
                                state<=IDLE;    
                        end
                    LOAD:
                            begin

                                    // FIFO data is now ready in rdata_fifo
                                    packet <= {1'b1, rdata_fifo, 1'b0};
                                    state <= SHIFT;
                                    bit_count<=4'd0;
                                    TXD<=TXD;
                                                                   
                            end    
                    
                    SHIFT: 
                            begin
                                if(count==4'd15)
                                    begin
                                        if(bit_count<10)
                                            begin
                                            TXD<=packet[bit_count];
                                            bit_count<=bit_count+4'd1;
                                            count<=4'd0;
                                            end
                                        else
                                            begin
                                            state<=LOAD_NEXT;
                                            TXD<=TXD;
                                            count<=4'd0;
                                            bit_count<=4'd0;
                                            end
                                    end
                                else
                                    count<=count+4'd1;            
                            end    
                    
                    LOAD_NEXT:
                        begin
                            if(!rempty_fifo)
                                begin
                                    rinc_fifo<=1'b1;
                                    state<=LOAD; 
                                end
                            else
                                state<=IDLE;                                 
                        end        
                endcase
            end    
    end
endmodule

