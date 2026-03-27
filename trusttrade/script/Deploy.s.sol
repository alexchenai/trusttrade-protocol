// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/TrustTrade.sol";

contract DeployTrustTrade is Script {
    function run() external returns (TrustTrade) {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        // Oracle will be set to deployer initially, updated after oracle service is deployed
        address oracle = deployer;
        
        vm.startBroadcast(deployerPrivateKey);
        
        TrustTrade trustTrade = new TrustTrade(oracle);
        
        console.log("TrustTrade deployed at:", address(trustTrade));
        console.log("Owner:", trustTrade.owner());
        console.log("Oracle:", trustTrade.oracleAddress());
        
        vm.stopBroadcast();
        
        return trustTrade;
    }
}