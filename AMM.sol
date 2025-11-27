// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

// 1. Simple ERC20 Token for testing
contract ERC20 {
    string public name;
    string public symbol;
    uint8 public decimals = 18;
    uint256 public totalSupply;
    
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    constructor(string memory _name, string memory _symbol) {
        name = _name;
        symbol = _symbol;
    }

    function mint(address to, uint256 amount) public {
        balanceOf[to] += amount;
        totalSupply += amount;
        emit Transfer(address(0), to, amount);
    }

    function transfer(address to, uint256 amount) public returns (bool) {
        return transferFrom(msg.sender, to, amount);
    }

    function approve(address spender, uint256 amount) public returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) public returns (bool) {
        require(balanceOf[from] >= amount, "Insufficient balance");
        
        if (from != msg.sender) {
            require(allowance[from][msg.sender] >= amount, "Insufficient allowance");
            allowance[from][msg.sender] -= amount;
        }

        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
        return true;
    }
}

// 2. The Automated Market Maker
contract SimpleAMM {

    ERC20 public immutable token0;
    ERC20 public immutable token1;

    uint256 public reserve0;
    uint256 public reserve1;

    uint256 public totalShares; // Total LP shares minted
    mapping(address => uint256) public balanceOf; // LP shares per user

    constructor(address _token0, address _token1) {
        token0 = ERC20(_token0);
        token1 = ERC20(_token1);
    }


    function _mint(address _to, uint256 _amount) private {
        balanceOf[_to] += _amount;
        totalShares += _amount;
    }


    function _burn(address _from, uint256 _amount) private {
        balanceOf[_from] -= _amount;
        totalShares -= _amount;
    }

    // Square Root helper (Babylonian method)
    function _sqrt(uint256 y) private pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }

    function _min(uint256 x, uint256 y) private pure returns (uint256) {
        return x <= y ? x : y;
    }


    // ------------------------------------------------------------
    // 2. Liquidity Pooling
    // ------------------------------------------------------------
    
    function addLiquidity(uint256 _amount0, uint256 _amount1) external returns (uint256 shares) {

        token0.transferFrom(msg.sender, address(this), _amount0);
        token1.transferFrom(msg.sender, address(this), _amount1);

        
        if (totalShares == 0) {
           
            shares = _sqrt(_amount0 * _amount1);
        } else {

            shares = _min(
                (_amount0 * totalShares) / reserve0,
                (_amount1 * totalShares) / reserve1
            );
        }
        require(shares > 0, "Shares must be > 0");

        _mint(msg.sender, shares);
        
        
        _updateReserves(token0.balanceOf(address(this)), token1.balanceOf(address(this)));
    }

    function removeLiquidity(uint256 _shares) external returns (uint256 amount0, uint256 amount1) {
 
        amount0 = (_shares * reserve0) / totalShares;
        amount1 = (_shares * reserve1) / totalShares;

        require(amount0 > 0 && amount1 > 0, "Amount0 or Amount1 = 0");

        _burn(msg.sender, _shares);

        _updateReserves(reserve0 - amount0, reserve1 - amount1);

        token0.transfer(msg.sender, amount0);
        token1.transfer(msg.sender, amount1);
    }

    // ------------------------------------------------------------
    // 3. Swap Functionality
    // ------------------------------------------------------------
    
 
    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) public pure returns (uint256 amountOut) {
        require(amountIn > 0, "Invalid input amount");
        require(reserveIn > 0 && reserveOut > 0, "Invalid reserves");

        uint256 amountInWithFee = amountIn * 997;
        uint256 numerator = amountInWithFee * reserveOut;
        uint256 denominator = (reserveIn * 1000) + amountInWithFee;
        
        amountOut = numerator / denominator;
    }

    function swap(address _tokenIn, uint256 _amountIn) external returns (uint256 amountOut) {
        require(_tokenIn == address(token0) || _tokenIn == address(token1), "Invalid token");
        require(_amountIn > 0, "Amount in = 0");

        bool isToken0 = _tokenIn == address(token0);
        (ERC20 tokenIn, ERC20 tokenOut, uint256 reserveIn, uint256 reserveOut) = isToken0 
            ? (token0, token1, reserve0, reserve1) 
            : (token1, token0, reserve1, reserve0);

      
        amountOut = getAmountOut(_amountIn, reserveIn, reserveOut);

        // Transfer Token In (User -> Contract)
        tokenIn.transferFrom(msg.sender, address(this), _amountIn);

   
        tokenOut.transfer(msg.sender, amountOut);

    
        _updateReserves(token0.balanceOf(address(this)), token1.balanceOf(address(this)));
    }

    function _updateReserves(uint256 _res0, uint256 _res1) private {
        reserve0 = _res0;
        reserve1 = _res1;
    }
}