// SPDX-License-Identifier: AGPL-3.0
pragma solidity ^0.8.18;

import {USDCToUSDS} from "../src/USDCToUSDS.sol";
import {IStrategyInterface} from "../src/interfaces/IStrategyInterface.sol";

import "forge-std/Script.sol";

interface ICentralAprOracle {
    function setOracle(address _strategy, address _oracle) external;
}

interface IRemappingOracle {
    function setRemapping(address _strategy, address _vault) external;
}

interface ICommonReportTrigger {
    function setCustomStrategyTrigger(address _strategy, address _trigger) external;
}

// ---- Usage ----
// forge script script/Deploy.s.sol:Deploy --verify -g 150 --slow --etherscan-api-key $KEY --rpc-url $RPC_URL --broadcast

contract Deploy is Script {
    address public constant DEPLOYER = 0x420ACF637D662b80cca8bEfb327AA24039E7e0Fa; // gm.johnnyonline.eth
    address public constant SMS = 0x16388463d60FFE0661Cf7F1f31a7D658aC790ff7; // sms mainnet
    address public constant SAMS = 0xe5e2Baf96198c56380dDD5E992D7d1ADa0e989c0; // sams mainnet
    address public constant ACCOUNTANT = 0x5A74Cb32D36f2f517DB6f7b0A0591e09b22cDE69; // sms accountant
    address public constant YHAAS = 0x604e586F17cE106B64185A7a0d2c1Da5bAce711E; // yHaaS mainnet

    address public constant YVUSDS_1 = 0x182863131F9a4630fF9E27830d945B1413e347E8; // target vault
    address public constant YVUSD = 0x696d02Db93291651ED510704c9b286841d506987;
    address public constant YVUSDC_1 = 0xBe53A109B494E5c9f97b9Cd39Fe969BE68BF6204;
    address public constant YVFLEXUSDC = 0x863687e4E9751b57F38b4B0ebA04744C72d0f7B8;
    address public constant YVFLEXCAPUSDC = 0x9A0a81c331f34825baeBb180832A659a6Aa5F38C;
    address public constant YVFLEXINFINIFIUSDC = 0x495A949d8b37AcCC28607CaFd02Cb600d9D90bfe;

    ICentralAprOracle public constant APR_ORACLE = ICentralAprOracle(0x1981AD9F44F2EA9aDd2dC4AD7D075c102C70aF92);
    IRemappingOracle public constant REMAPPING_ORACLE = IRemappingOracle(0xf98b83F3eFEbd031D673953C7125451686fAeF34); // target vault apr net of its fee
    ICommonReportTrigger public constant REPORT_TRIGGER =
        ICommonReportTrigger(0xf8dF17a35c88AbB25e83C92f9D293B4368b9D52D);
    address public constant FIXED_REPORT_TRIGGER = 0xb9F57B62Cbe9463da16E5b75e3B809321a0eA871; // report every 3 days

    string public constant NAME = "USDC to yvUSDS-1 Depositor";

    function run() public {
        uint256 _pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        require(vm.addr(_pk) == DEPLOYER, "!deployer");

        vm.startBroadcast(_pk);

        address[5] memory _vaults = [YVUSD, YVUSDC_1, YVFLEXUSDC, YVFLEXCAPUSDC, YVFLEXINFINIFIUSDC];
        for (uint256 i = 0; i < _vaults.length; i++) {
            IStrategyInterface _strategy = IStrategyInterface(address(new USDCToUSDS(YVUSDS_1, NAME)));

            USDCToUSDS(address(_strategy)).setAllowed(_vaults[i], true);
            _strategy.setPerformanceFee(0);
            _strategy.setProfitMaxUnlockTime(0);
            _strategy.setPerformanceFeeRecipient(ACCOUNTANT);
            _strategy.setKeeper(YHAAS);
            _strategy.setEmergencyAdmin(SAMS);
            _strategy.setPendingManagement(SMS);

            REMAPPING_ORACLE.setRemapping(address(_strategy), YVUSDS_1);
            APR_ORACLE.setOracle(address(_strategy), address(REMAPPING_ORACLE));
            REPORT_TRIGGER.setCustomStrategyTrigger(address(_strategy), FIXED_REPORT_TRIGGER);

            console.log("Strategy for %s: %s", _vaults[i], address(_strategy));
        }

        vm.stopBroadcast();
    }
}

// ---- Deployed on Tokenized Strategy 3.1.0, being replaced ----
// Strategy for yvUSD: 0x31c92Fe1DEF31e0a280f5a1BB7b30b4BB4B072A0
// Strategy for yvUSDC-1: 0xcb1Eb72F2a27E9EAD2e2Fb3F0AAC7E4Ee39F2EeB
// Strategy for yvFLEXUSDC: 0x3bf60b6Cd2a0d5543Fbb680a287E204B49B3544b
// Strategy for YVFLEXCAPUSDC: 0x89C5B5b72Bf405f70F1369B7e801bC5555f4a797
// Strategy for YVFLEXINFINIFIUSDC: 0xf57cC63fcFE95c4063bd15110bD581846a43479D

// ---- Deployed on Tokenized Strategy 3.0.4 ----
// Strategy for yvUSD: 0x6b0C084062fA1c1AA3353E0Ac8367d41AD33aA79
// Strategy for yvUSDC-1: 0x375F4d5e47CA343b3791B28366143FDFfd7ABB79
// Strategy for yvFlexUSDC: 0x93064AFDe9B058Be6a797E696095131def499Fad
// Strategy for yvFlexCapUSDC: 0x99B4A3bbFc477fbb01EfB76F6D7D5Efb69c85a16
// Strategy for yvFlexInfiniFiUSDC: 0x0437e206f0d3D5BC9B6Ab164F64a33617EDC69a2
