module apb_uart_regs (
    input  wire        PCLK,
    input  wire        PRESETn,

    // APB interface
    input  wire        PSEL,
    input  wire        PENABLE,
    input  wire        PWRITE,
    input  wire [11:0] PADDR,
    input  wire [31:0] PWDATA,
    output reg  [31:0] PRDATA,
    output reg         PREADY,
    output wire        PSLVERR,

    // RX FIFO (PCLK domain)
    input  wire [7:0]  rx_fifo_rdata,
    input  wire        rx_fifo_empty,
    input  wire        rx_fifo_full,
    input  wire        rx_fifo_winc,
    output reg         rx_fifo_rinc,

    // TX FIFO (PCLK domain)
    output reg  [7:0]  tx_fifo_wdata,
    input  wire        tx_fifo_full,
    input  wire        tx_fifo_empty,
    output reg         tx_fifo_winc,

    // Interrupt outputs
    output wire        UARTINT,
    output wire        RXINT,
    output wire        TXINT,
    output wire        RXOVRINT,
    output wire        TXOVRINT,

    // Control outputs
    output wire        TXEN,
    output wire        RXEN,

    output reg  [19:0] BAUDDIV
);

    // ------------------------------------------------------------
    // Address map
    // ------------------------------------------------------------
    localparam ADDR_DATA    = 12'h000;
    localparam ADDR_STATE   = 12'h004;
    localparam ADDR_CTRL    = 12'h008;
    //localparam ADDR_INT     = 12'h00C;
    localparam ADDR_BAUDDIV = 12'h010;

    // ------------------------------------------------------------
    // Registers
    // ------------------------------------------------------------
    reg [6:0] CTRL;
    reg [3:2] STATE;        // [3]=RXOVR, [2]=TXOVR
    //reg [3:0] INTSTATUS;    // [3]=RXOVRINT, [2]=TXOVRINT, [1]=RXINT, [0]=TXINT

    reg rx_empty_d;
    reg tx_empty_d;

    // ------------------------------------------------------------
    // APB READY (FIFO backpressure)
    // ------------------------------------------------------------
    always @(*) begin
        PREADY = 1'b1;
        if (PSEL && PENABLE) begin
            if (!PWRITE && PADDR == ADDR_DATA && rx_fifo_empty)
                PREADY = 1'b0;
            if ( PWRITE && PADDR == ADDR_DATA && tx_fifo_full)
                PREADY = 1'b0;
        end
    end

    assign PSLVERR = 1'b0;

    // ------------------------------------------------------------
    // Read mux
    // ------------------------------------------------------------
    wire rxfull = ~rx_fifo_empty; // RX data available
    wire txfull =  ~tx_fifo_full;  // TX can accept data

    always @(*) begin
        PRDATA = 32'h0;
        case (PADDR)
            ADDR_DATA:    PRDATA = {24'h0, rx_fifo_rdata};
            ADDR_STATE:   PRDATA = {28'h0, STATE[3], STATE[2], rxfull, txfull};
            ADDR_CTRL:    PRDATA = {25'h0, CTRL};
            //ADDR_INT:     PRDATA = {28'h0, INTSTATUS};
            ADDR_BAUDDIV: PRDATA = {12'h0, BAUDDIV};
            default:      PRDATA = 32'h0;
        endcase
    end

    // ------------------------------------------------------------
    // Sequential logic
    // ------------------------------------------------------------
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            CTRL         <= 7'h0;
            BAUDDIV      <= 20'd0;
            STATE        <= 2'b00;
           // INTSTATUS    <= 4'b0;
            rx_fifo_rinc <= 1'b0;
            tx_fifo_winc <= 1'b0;
            tx_fifo_wdata<= 8'h0;
            rx_empty_d   <= 1'b1;
            tx_empty_d   <= 1'b1;
        end else begin
    //        STATE[1] <= ~rx_fifo_empty;
      //      STATE[0] <= tx_fifo_full;
            rx_fifo_rinc <= 1'b0;
            tx_fifo_winc <= 1'b0;

            rx_empty_d <= rx_fifo_empty;
            tx_empty_d <= tx_fifo_empty;

            // -------------------------
            // INTSTATUS clear (priority)
            // -------------------------
            //if (PSEL && PENABLE && PREADY && PWRITE && PADDR == ADDR_INT)
            //    INTSTATUS <= INTSTATUS & ~PWDATA[3:0];

            // -------------------------
            // APB accesses
            // -------------------------
            if (PSEL && PENABLE && PREADY) begin
                case (PADDR)

                    ADDR_DATA: 
                    begin
                        if (!PWRITE)
                            begin
                                if (!rx_fifo_empty)
                                    rx_fifo_rinc <= 1'b1;
                                end 
                        else 
                            begin
                                if (!tx_fifo_full) 
                                    begin
                                        tx_fifo_wdata <= PWDATA[7:0];
                                        tx_fifo_winc  <= 1'b1;
                                    end
                            end
                    end


                    ADDR_CTRL:
                        if (PWRITE)
                        CTRL <= PWDATA[6:0];


                    ADDR_BAUDDIV:
                            if (PWRITE)
                                BAUDDIV <= (PWDATA[19:0] < 20'd16) ? 20'd16 : PWDATA[19:0];


                    ADDR_STATE:
                                    if (PWRITE) begin
                                        if (PWDATA[3]) STATE[3] <= 1'b0;
                                        if (PWDATA[2]) STATE[2] <= 1'b0;
                                    end


                   
                endcase
            end

            // -------------------------
            // Overrun detection (buffer events)
            // -------------------------
            if (PSEL && PENABLE && PWRITE && PADDR == ADDR_STATE && rx_fifo_winc && rx_fifo_full && !STATE[3]) begin
                STATE[3]     <= 1'b1;
                //INTSTATUS[3] <= 1'b1;
            end

            if (PSEL && PENABLE && PWRITE && PADDR == ADDR_STATE && tx_fifo_full && !STATE[2]) begin
                STATE[2]     <= 1'b1;
                //INTSTATUS[2] <= 1'b1;
            end

            // -------------------------
            // RX / TX interrupts (edge-based)
            // -------------------------
            //if (rx_empty_d && !rx_fifo_empty)
            //    INTSTATUS[1] <= 1'b1;

            //if (!tx_empty_d && tx_fifo_empty)
            //    INTSTATUS[0] <= 1'b1;
        end
    end

    // ------------------------------------------------------------
    // Interrupt outputs
    // ------------------------------------------------------------
    //assign RXINT    = CTRL[3] & INTSTATUS[1];
    //assign TXINT    = CTRL[2] & INTSTATUS[0];
    //assign RXOVRINT = CTRL[5] & INTSTATUS[3];
    //assign TXOVRINT = CTRL[4] & INTSTATUS[2];

    //assign UARTINT = RXINT | TXINT | RXOVRINT | TXOVRINT;

    // ------------------------------------------------------------
    // Control outputs
    // ------------------------------------------------------------
    assign RXEN = CTRL[1];
    assign TXEN = CTRL[0];

endmodule

