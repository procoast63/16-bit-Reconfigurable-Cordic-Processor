# Literature Review — Verified References & Citation Map (EC-498 CORDIC project)
Verified against primary sources, Oct 2026. IEEE-style. Teammate: confirm the [VERIFY]
items on IEEE Xplore, then renumber [1]..[N] by order of first appearance in the prose.
Preprints are marked; prefer the published-journal/conference version where one exists.

## Clean reference list (IEEE format)

[1]  J. E. Volder, "The CORDIC trigonometric computing technique," IRE Trans. Electron.
     Comput., vol. EC-8, no. 3, pp. 330-334, Sep. 1959.
[2]  J. S. Walther, "A unified algorithm for elementary functions," in Proc. AFIPS Spring
     Joint Comput. Conf., 1971, pp. 379-385.
[3]  X. Hu, R. G. Harber, and S. C. Bass, "Expanding the range of convergence of the CORDIC
     algorithm," IEEE Trans. Comput., vol. 40, no. 1, pp. 13-21, Jan. 1991.  [VERIFY vol/pp]
[4]  P. K. Meher, J. Valls, T.-B. Juang, K. Sridharan, and K. Maharatna, "50 years of CORDIC:
     Algorithms, architectures, and applications," IEEE Trans. Circuits Syst. I, Reg. Papers,
     vol. 56, no. 9, pp. 1893-1907, Sep. 2009, doi: 10.1109/TCSI.2009.2025803.
[5]  R. Andraka, "A survey of CORDIC algorithms for FPGA based computers," in Proc. ACM/SIGDA
     6th Int. Symp. Field Programmable Gate Arrays (FPGA), 1998, pp. 191-200.
[6]  A. Teman, A. Jha, G. Prasath SL, G. Raut, M. Lokhande, S. V. Jaya Chand, T. Dewangan, and
     S. K. Vishvakarma, "CORDIC Is All You Need," arXiv:2503.11685, 2025.  [PREPRINT]
[7]  O. Kokane, G. Raut, S. Ullah, M. Lokhande, A. Teman, A. Kumar, and S. K. Vishvakarma,
     "Retrospective: A CORDIC based configurable activation function for NN applications
     (DA-VINCI)," in Proc. IEEE Comput. Soc. Annu. Symp. VLSI (ISVLSI), 2025.  [VERIFY pp; also on arXiv:2503.14354]
[8]  G. Raut et al., "A CORDIC based configurable activation function for ANN applications," in
     Proc. IEEE Comput. Soc. Annu. Symp. VLSI (ISVLSI), 2020.  [VERIFY author list & pp; Synopsys DC 45 nm]
[9]  Z. Duan, Y. Shen, L. Zhao, C. Gao, and [.] Wang, "A reconfigurable high-precision and
     energy-efficient circuit design of Sigmoid, Tanh and Softmax activation functions,"
     IEEE, 2023.  [VERIFY full venue name & pp; IEEE Xplore doc 10364285]
[10] T. Yang, Y. Wei, Z. Tu, H. Zeng, M. A. Kinsy, N. Zheng, and P. Ren, "Design space
     exploration of neural network activation function circuits," IEEE Trans. Comput.-Aided
     Design Integr. Circuits Syst. (TCAD), vol. 38, no. 10, pp. 1974-1978, 2019,
     doi: 10.1109/TCAD.2018.2871198.   (Journal version of arXiv:1810.08650)
[11] J. G. Delgado-Frias et al., "Sigmoid generators for neural computing using piecewise
     approximations," IEEE Trans. Comput., vol. 45, no. 9, 1996.  [VERIFY authors/pp]
[12] [authors incl. F. Lombardi], "Approximate softmax functions for energy-efficient deep
     neural networks," IEEE Trans. Very Large Scale Integr. (VLSI) Syst., 2023.  [VERIFY authors/vol/pp]
[13] Y. LeCun, L. Bottou, Y. Bengio, and P. Haffner, "Gradient-based learning applied to
     document recognition," Proc. IEEE, vol. 86, no. 11, pp. 2278-2324, 1998.
[14] B. Jacob et al., "Quantization and training of neural networks for efficient
     integer-arithmetic-only inference," in Proc. IEEE/CVF CVPR, 2018, pp. 2704-2713.  [VERIFY pp]
[15] M. Shalan and T. Edwards, "Building OpenLANE: A 130nm OpenROAD-based tapeout-proven flow:
     Invited paper," in Proc. IEEE/ACM Int. Conf. Comput.-Aided Design (ICCAD), 2020, pp. 1-6.
[16] T. Ansell and M. Saligane, "The missing pieces of open design enablement: A recent history
     of Google's efforts," in Proc. IEEE/ACM Int. Conf. Comput.-Aided Design (ICCAD), 2020.  [Sky130 PDK; VERIFY title/pp]
[17] C. Wolf, "Yosys Open SYnthesis Suite." [Online]. Available: https://yosyshq.net/yosys/

## Optional extras (use only if you need more depth; all IEEE)
[18] S. Aggarwal, P. K. Meher, and K. Khare, "Concept, design, and implementation of
     reconfigurable CORDIC," IEEE Trans. VLSI Syst., vol. 24, no. 4, pp. 1588-1592, 2016.
[19] (LSTM) "A unified parallel CORDIC-based hardware architecture for LSTM network
     acceleration," IEEE Trans. Comput.  [VERIFY authors/vol/pp]
[20] B. Rao et al., "Exploring hardware activation function design: CORDIC architecture in
     diverse floating formats," in Proc. IEEE Int. Symp. Quality Electronic Design (ISQED), 2024.  [VERIFY]

## Citation map — which reference backs which claim
- "CORDIC does transcendental fns with shift-add; one core, many fns" -> [1],[2],[4]
- "hyperbolic mode gives sinh/cosh -> exp/tanh; unified algorithm" -> [2],[4]
- "convergence domain limit & range extension (our next step)" -> [3]
- "FPGA CORDIC practice / survey" -> [4],[5]
- "closest prior art: configurable CORDIC activation engine (the thing we reproduce)" -> [6],[7],[8]
- "reconfigurable CORDIC reuses units for exp & division in softmax; adjustable accuracy" -> [9]
- "NNs are largely insensitive to activation precision; design-space of AF circuits" -> [10]
- "PWL/LUT baselines for activations" -> [10],[11]
- "softmax hardware approximation baseline" -> [12]
- "MNIST / LeNet benchmark for validation" -> [13]
- "quantized / integer-only inference methodology" -> [14]
- "open-source RTL-to-GDSII flow & open PDK = our reproducibility angle" -> [15],[16],[17]
- "research gap: prior work closed-flow + accuracy reported in isolation" -> synthesize from [6],[7],[8],[9] (closed flows) + [10] (precision insight)
