# Literature Review — 16-bit Configurable CORDIC Processor (FPGA + ASIC)
Verified Oct 2026. Teammate: confirm [VERIFY] entries on IEEE Xplore and format all in IEEE style.
Preprints are marked; prefer the published venue where one exists. Lead citations with the
established journal/conference papers ([3],[7],[11]); mark 2025–2026 arXiv items as preprints.

## A. Foundations of CORDIC
**[1] J. E. Volder, "The CORDIC trigonometric computing technique," IRE Trans. Electron. Comput., vol. EC-8, no. 3, pp. 330–334, 1959.**
- Contribution: the original CORDIC algorithm — computes sine/cosine/rotation using only shifts and adds.
- Inspiration: the base algorithm our processor implements; cite as the origin.

**[2] J. S. Walther, "A unified algorithm for elementary functions," in Proc. AFIPS Spring Joint Comput. Conf., 1971, pp. 379–385.**
- Contribution: generalizes CORDIC to circular, hyperbolic and linear coordinate systems — yielding trig, sinh/cosh (hence exp/ln), and multiply/divide from one datapath.
- Inspiration: the theoretical basis for our ONE configurable engine computing many functions.

## B. Surveys & architectures (iterative / pipelined / reconfigurable)
**[3] P. K. Meher, J. Valls, T.-B. Juang, K. Sridharan, and K. Maharatna, "50 years of CORDIC: Algorithms, architectures, and applications," IEEE Trans. Circuits Syst. I, vol. 56, no. 9, pp. 1893–1907, 2009.**
- Contribution: the canonical CORDIC survey — iterative vs unrolled vs pipelined architectures, scaling, applications across DSP/comms/graphics.
- Inspiration: our architecture choices and the iterative-vs-pipelined analysis; primary reference.

**[4] R. Andraka, "A survey of CORDIC algorithms for FPGA based computers," in Proc. ACM/SIGDA Int. Symp. FPGA, 1998, pp. 191–200.**
- Contribution: FPGA-specific CORDIC implementation survey (fixed-point, iteration count, resource use).
- Inspiration: guidance for Phase B (Vivado FPGA implementation).

**[5] S. Aggarwal, P. K. Meher, and K. Khare, "Concept, design, and implementation of reconfigurable CORDIC," IEEE Trans. Very Large Scale Integr. (VLSI) Syst., vol. 24, no. 4, pp. 1588–1592, 2016.**
- Contribution: a reconfigurable CORDIC supporting multiple modes with low overhead.
- Inspiration: directly supports our runtime mode/function-select processor.

**[6] X. Hu, R. G. Harber, and S. C. Bass, "Expanding the range of convergence of the CORDIC algorithm," IEEE Trans. Comput., vol. 40, no. 1, pp. 13–21, 1991.**
- Contribution: techniques to extend CORDIC's limited convergence domain.
- Inspiration: the range-reduction needed for full-range function computation.

## C. CORDIC for functions / neural-activation processors (closest prior art)
**[7] G. Raut et al., "A CORDIC based configurable activation function for ANN applications," in Proc. IEEE Comput. Soc. Annu. Symp. VLSI (ISVLSI), 2020.**  [VERIFY authors/pp]
- Contribution: realizes tanh AND sigmoid on one hyperbolic-rotation CORDIC core; Synopsys DC, 45 nm. Reports 8/12/16-bit ASIC: area ≈ 2145 / 2377 / 2825 µm², dynamic power ≈ 510 / 635 / 896 µW, delay ≈ 6.1 / 7.6 / 8.9 ns, 5 iterations; 29% area and 42% power improvement over baselines.
- Inspiration: **the closest comparison point for our Phase-C ASIC analysis — directly comparable 16-bit numbers.**

**[8] O. Kokane, G. Raut, S. Ullah, M. Lokhande, A. Teman, A. Kumar, and S. K. Vishvakarma, "Retrospective: A CORDIC based configurable activation function for NN applications (DA-VINCI)," in Proc. IEEE ISVLSI, 2025 (also arXiv:2503.14354).**  [PREPRINT/recent]
- Contribution: runtime-reconfigurable Swish/SoftMax/SELU/GELU/Sigmoid/Tanh/ReLU on one CORDIC core; 28 nm, ≈ 2138 µm², with 11.5× area and 17.3× power improvement over RECON.
- Inspiration: state-of-the-art reconfigurable CORDIC AF; defines our positioning (we reproduce/extend, don't claim novelty).

**[9] A. Teman et al., "CORDIC Is All You Need," arXiv:2503.11685, 2025.**  [PREPRINT]
- Contribution: pipelined CORDIC engine for both MAC and nonlinear activations; Pareto analysis of pipeline stages; 28 nm, and FPGA with up to 2.5× resource and 3× power savings vs prior.
- Inspiration: the pipelined-variant design and the accuracy-vs-cost Pareto methodology.

**[10] Z. Duan et al., "A reconfigurable high-precision and energy-efficient circuit design of Sigmoid, Tanh and Softmax activation functions," IEEE, 2023.**  [VERIFY venue/pp]
- Contribution: reuses CORDIC units for exp and division in softmax; fast-convergence CORDIC to cut iterations; adjustable accuracy.
- Inspiration: iteration reduction and softmax-via-CORDIC.

**[11] Y. LeCun, L. Bottou, Y. Bengio, and P. Haffner, "Gradient-based learning applied to document recognition," Proc. IEEE, vol. 86, no. 11, pp. 2278–2324, 1998.**
- Contribution: MNIST / LeNet — the standard benchmark.
- Inspiration: if an application demo is kept, the dataset for validating the processor in a real NN.

## D. Design-space exploration & multi-precision CORDIC (methodology + comparison data)
**[12] T. Yang, Y. Wei, Z. Tu, H. Zeng, M. A. Kinsy, N. Zheng, and P. Ren, "Design space exploration of neural network activation function circuits," IEEE Trans. Comput.-Aided Design Integr. Circuits Syst. (TCAD), vol. 38, no. 10, pp. 1974–1978, 2019 (arXiv:1810.08650).**
- Contribution: compares LUT/PWL/CORDIC for activation circuits; finds NNs are largely insensitive to activation precision; notes CORDIC needs less area than LUTs but more clock cycles.
- Inspiration: our precision/iteration design-space methodology and the CORDIC-vs-LUT framing.

**[13] A. B. Rahane et al., "Flex-PE: Flexible and SIMD multi-precision processing element for AI workloads," arXiv:2412.11702, 2024.**  [VERIFY]
- Contribution: multi-precision (4/8/16/32-bit) CORDIC-based processing element; FPGA comparison tables; relates CORDIC stage count to accuracy; evaluated on ResNet-18/VGG-16, CIFAR-100.
- Inspiration: multi-precision processor design and iterations-vs-accuracy data.

**[14] (recent) "Hardware-efficient FPGA implementation of sigmoid using mixed-radix hyperbolic-rotation CORDIC," arXiv:2604.23547, 2025.**  [VERIFY — recent preprint]
- Contribution: radix-2/radix-4 CORDIC reducing iterations; Virtex-7 FPGA at ≈ 835 slices, zero DSP, MAE ≈ 4.23×10⁻⁴.
- Inspiration: FPGA-efficient CORDIC and convergence acceleration for Phase B.

## Research gap (this is the section to lead with)
Across the literature, CORDIC processors and CORDIC-based activation units are almost always characterized on a **single platform** — either an FPGA board *or* a closed-flow ASIC node — and rarely both, from the *same* RTL, under one methodology. The accuracy-vs-cost design space (bit-width × iteration count × iterative-vs-pipelined) is seldom mapped **across both platforms together**, and a fully golden-model-verified 16-bit *reconfigurable multi-function* CORDIC processor taken end-to-end from HDL → FPGA → transistor-level (Cadence) physical design is not readily available as a single, reproducible study.

**This project fills that gap** by (i) designing and verifying a 16-bit configurable CORDIC processor in Verilog against a fixed-point golden model, (ii) implementing it on FPGA (resource/timing), and (iii) taking the same design to transistor-level in Cadence (area/power/timing), then analysing the trade-offs across precision, iterations, and architecture (iterative vs pipelined) and across the two platforms.

**Honest positioning:** the CORDIC algorithm is well-established; the contribution is **implementation completeness, reconfigurability, and a verified cross-platform (FPGA + ASIC) design-space analysis** — not a new algorithm. Frame "technical novelty" exactly this way and it is fully defensible.
