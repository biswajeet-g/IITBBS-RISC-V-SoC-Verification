wvCreateWindow
wvConvertFile -win $_nWave2 -o \
           "/home/cdsllab/23BECF84_Wintern/IITBBS26_Winternship_23BECF84/Verification_IP/APB_VIP/sim1/vcs/apb.vcd.fsdb" \
           "/home/cdsllab/23BECF84_Wintern/IITBBS26_Winternship_23BECF84/Verification_IP/APB_VIP/sim1/vcs/apb.vcd"
wvSetPosition -win $_nWave2 {("G1" 0)}
wvOpenFile -win $_nWave2 \
           {/home/cdsllab/23BECF84_Wintern/IITBBS26_Winternship_23BECF84/Verification_IP/APB_VIP/sim1/vcs/apb.vcd.fsdb}
wvSetPosition -win $_nWave2 {("G1" 0)}
nMemSetPreference
srcSetDisplayAttr -font {-fromGUI}
srcSetDisplayAttr -annotFont {DejaVu Sans Mono 9}
verdiSetActWin -win $_nWave2
verdiWindowResize -win $_Verdi_1 "510" "169" "900" "700"
verdiWindowResize -win $_Verdi_1 "510" "169" "900" "700"
verdiSetActWin -dock widgetDock_MTB_SOURCE_TAB_1
wvGetSignalOpen -win $_nWave2
wvGetSignalSetScope -win $_nWave2 "/tb_apb"
verdiSetActWin -win $_nWave2
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/transfer"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/transfer"
wvGetSignalOpen -win $_nWave2
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/transfer"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/m"
wvGetSignalSetScope -win $_nWave2 "/tb_apb/s"
wvSetPosition -win $_nWave2 {("G1" 11)}
wvSetPosition -win $_nWave2 {("G1" 11)}
wvAddSignal -win $_nWave2 -clear
wvAddSignal -win $_nWave2 -group {"G1" \
{/tb_apb/m/PCLK} -height 16 \
{/tb_apb/m/PRESETn} -height 16 \
{/tb_apb/m/PENABLE} -height 16 \
{/tb_apb/m/PADDR\[7:0\]} -height 16 \
{/tb_apb/m/PRDATA\[31:0\]} -height 16 \
{/tb_apb/m/PREADY} -height 16 \
{/tb_apb/s/PADDR\[7:0\]} -height 16 \
{/tb_apb/s/PCLK} -height 16 \
{/tb_apb/s/PENABLE} -height 16 \
{/tb_apb/s/PRDATA\[31:0\]} -height 16 \
{/tb_apb/s/PREADY} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"G2" \
}
wvSelectSignal -win $_nWave2 {( "G1" 11 )} 
wvSetPosition -win $_nWave2 {("G1" 11)}
wvSetPosition -win $_nWave2 {("G1" 11)}
wvSetPosition -win $_nWave2 {("G1" 11)}
wvAddSignal -win $_nWave2 -clear
wvAddSignal -win $_nWave2 -group {"G1" \
{/tb_apb/m/PCLK} -height 16 \
{/tb_apb/m/PRESETn} -height 16 \
{/tb_apb/m/PENABLE} -height 16 \
{/tb_apb/m/PADDR\[7:0\]} -height 16 \
{/tb_apb/m/PRDATA\[31:0\]} -height 16 \
{/tb_apb/m/PREADY} -height 16 \
{/tb_apb/s/PADDR\[7:0\]} -height 16 \
{/tb_apb/s/PCLK} -height 16 \
{/tb_apb/s/PENABLE} -height 16 \
{/tb_apb/s/PRDATA\[31:0\]} -height 16 \
{/tb_apb/s/PREADY} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"G2" \
}
wvSelectSignal -win $_nWave2 {( "G1" 11 )} 
wvSetPosition -win $_nWave2 {("G1" 11)}
wvGetSignalClose -win $_nWave2
wvZoomIn -win $_nWave2
wvZoomOut -win $_nWave2
verdiSetActWin -dock widgetDock_MTB_SOURCE_TAB_1
wvSelectGroup -win $_nWave2 {G2}
verdiSetActWin -win $_nWave2
wvSelectGroup -win $_nWave2 {G1}
wvZoom -win $_nWave2 0.000000 54.085848
wvPrint -win $_nWave2 -value off -legend off -inclinewidth off -stretchsignal off \
        -bypaperlayout off -start 0.000000 -end 54.086000 -slice 54.086000 \
        -printallpages on -paper A4 -color -file \
        "/home/cdsllab/23BECF84_Wintern/IITBBS26_Winternship_23BECF84/Verification_IP/APB_VIP/sim1/vcs/apb_waveform_verdi.pdf"
wvZoomOut -win $_nWave2
wvZoomOut -win $_nWave2
wvZoomOut -win $_nWave2
wvZoomIn -win $_nWave2
wvZoomIn -win $_nWave2
wvZoomOut -win $_nWave2
wvZoomOut -win $_nWave2
wvSaveSignal -win $_nWave2 \
           "/home/cdsllab/23BECF84_Wintern/IITBBS26_Winternship_23BECF84/Verification_IP/APB_VIP/sim1/vcs/verdiLog/novas_autosave.ses.wave.0"
debExit
