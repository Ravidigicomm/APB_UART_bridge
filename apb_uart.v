module apb_uart (
    // ---------------- APB ----------------
    input  wire        PCLK,
    input  wire        PRESETn,
    input  wire        PSEL,
    input  wire        PENABLE,
    input  wire        PWRITE,
    input  wire [11:0] PADDR,
    input  wire [31:0] PWDATA,
    output wire [31:0] PRDATA,
    output wire        PREADY,
    output wire        PSLVERR,

    // ---------------- UART ----------------
    input  wire RXD,
    output wire TXD

    // ---------------- Interrupt ----------
    //output wire UARTINT
);

    // =========================================================
    // Control / baud
    // =========================================================
    wire        TXEN;
    wire        RXEN;
    wire [19:0] BAUDDIV;
    wire        baud_clk;

    // =========================================================
    // TX FIFO signals
    // =========================================================
    wire [7:0] tx_fifo_wdata;   // APB -> FIFO
    wire       tx_fifo_winc;
    wire       tx_fifo_wfull;

    wire [7:0] tx_fifo_rdata;   // FIFO -> UART TX
    wire       tx_fifo_rinc;
    wire       tx_fifo_rempty;

    // =========================================================
    // RX FIFO signals
    // =========================================================
    wire [7:0] rx_fifo_wdata;   // UART RX -> FIFO
    wire       rx_fifo_winc;
    wire       rx_fifo_wfull;

    wire [7:0] rx_fifo_rdata;   // FIFO -> APB
    wire       rx_fifo_rinc;
    wire       rx_fifo_rempty;

    // =========================================================
    // Baud tick generator
    // =========================================================
    baudtick_generator u_baudgen (
        .sysclk   (PCLK),
        .rstn     (PRESETn),
        .BAUDDIV  (BAUDDIV),
        .BAUDTICK (baud_clk)
    );

    // =========================================================
    // TX FIFO  (APB ? UART)
    // =========================================================
    fifo1 #(.DSIZE(8), .ASIZE(4)) u_tx_fifo (
        // write side (APB clock)
        .wclk   (PCLK),
        .wrst_n (PRESETn),
        .winc   (tx_fifo_winc),
        .wdata  (tx_fifo_wdata),
        .wfull  (tx_fifo_wfull),

        // read side (baud clock)
        .rclk   (baud_clk),
        .rrst_n (PRESETn),
        .rinc   (tx_fifo_rinc),
        .rdata  (tx_fifo_rdata),
        .rempty (tx_fifo_rempty)
    );

    // =========================================================
    // RX FIFO  (UART ? APB)
    // =========================================================
    fifo1 #(.DSIZE(8), .ASIZE(4)) u_rx_fifo (
        // write side (baud clock)
        .wclk   (baud_clk),
        .wrst_n (PRESETn),
        .winc   (rx_fifo_winc),
        .wdata  (rx_fifo_wdata),
        .wfull  (rx_fifo_wfull),

        // read side (APB clock)
        .rclk   (PCLK),
        .rrst_n (PRESETn),
        .rinc   (rx_fifo_rinc),
        .rdata  (rx_fifo_rdata),
        .rempty (rx_fifo_rempty)
    );

    // =========================================================
    // UART TX
    // =========================================================
    uart_tx u_uart_tx (
        .baud_clk   (baud_clk),
        .TX_rstn    (PRESETn),
        .TX_enable  (TXEN),

        .TX_interrupt_enable         (1'b0),
        .TX_overrun_interrupt_enable (1'b0),
        .High_speed_test_mode_for_TX (1'b0),

        .TXD         (TXD),
        .rdata_fifo  (tx_fifo_rdata),
        .rempty_fifo (tx_fifo_rempty),
        .rinc_fifo   (tx_fifo_rinc)
    );

    // =========================================================
    // UART RX
    // =========================================================
    uart_rx u_uart_rx (
        .baud_clk   (baud_clk),
        .rx_rstn    (PRESETn),
        .rx_enable  (RXEN),

        .RXD        (RXD),
        .data_out   (rx_fifo_wdata),
        .winc_fifo  (rx_fifo_winc),
        .wfull_fifo (rx_fifo_wfull)        
    );

    // =========================================================
    // APB Register block
    // =========================================================
    apb_uart_regs u_regs (
        .PCLK    (PCLK),
        .PRESETn (PRESETn),
        .PSEL    (PSEL),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PADDR   (PADDR),
        .PWDATA  (PWDATA),
        .PRDATA  (PRDATA),
        .PREADY  (PREADY),
        .PSLVERR (PSLVERR),

        // RX FIFO (APB domain)
        .rx_fifo_rdata (rx_fifo_rdata),
        .rx_fifo_empty (rx_fifo_rempty),
        .rx_fifo_full  (rx_fifo_wfull),
        .rx_fifo_winc  (rx_fifo_winc),
        .rx_fifo_rinc  (rx_fifo_rinc),

        // TX FIFO (APB domain)
        .tx_fifo_wdata (tx_fifo_wdata),
        .tx_fifo_full  (tx_fifo_wfull),
        .tx_fifo_empty (tx_fifo_rempty),
        .tx_fifo_winc  (tx_fifo_winc),

        // Interrupts
        //.UARTINT  (UARTINT),
        .RXINT    (),
        .TXINT    (),
        .RXOVRINT (),
        .TXOVRINT (),

        // Control
        .TXEN     (TXEN),
        .RXEN     (RXEN),
        .BAUDDIV  (BAUDDIV)
    );

endmodule

